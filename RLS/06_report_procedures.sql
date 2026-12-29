<?code --
-- FILE 06_report_procedures.sql | database DataHub | objects 12 | extracted 2026-12-29 10:10:56
USE [DataHub];
GO

--#BEGIN [rep].[usp_client_as_at] | SQL_STORED_PROCEDURE | modified 2026-11-09 11:17:02 | chars 5160 | sha256 FD8071DC2B4A1F8F9CA81BCA7BFAA089DFF2455CE54992EA2C3FD9DA91839F69
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* =====================================================================================
   rep.usp_client_as_at
   -------------------------------------------------------------------------------------
   Client type and CRM / KAM "As at the end of the period" - one place for the rule, used by
   rep.usp_rpt_trx_detailed and rep.usp_rpt_trx_summary, so the detailed and the summary reports
   always show the same client type and CRM / KAM for a customer.

   The caller creates #client_as_at, inserts the customer keys it needs (customer_key = the
   rep.dim_customer version of the transaction, as stored in the fact), then runs
       EXEC rep.usp_client_as_at @as_at = <last date of the period>;
   which fills the other columns:

     customer    the rep.dim_customer version of the same customer_id that started latest on or
                 before @as_at; a customer whose first version starts after @as_at takes that first
                 version -> customer_name, client_id_type
     CRM / KAM   that version's crm_managing_id -> ref.user_rel (old_id) -> rep.dim_user version valid
                 on @as_at -> code, name, portfolio type, sector, department (no valid version = no CRM)

   #client_as_at (created by the caller, same definition in both report procedures):
       CREATE TABLE #client_as_at
       (
           customer_key        bigint         NOT NULL PRIMARY KEY,
           customer_name       nvarchar(400)  NULL,
           client_id_type      varchar(50)    NULL,
           crm_code            nvarchar(50)   NULL,
           crm_name            nvarchar(400)  NULL,
           crm_portfolio       nvarchar(100)  NULL,
           crm_sector_code     nvarchar(100)  NULL,
           crm_sector          nvarchar(400)  NULL,
           crm_department_code nvarchar(100)  NULL,
           crm_department      nvarchar(400)  NULL
       );
   ===================================================================================== */
CREATE   PROCEDURE rep.usp_client_as_at
    @as_at date
AS
BEGIN
    SET NOCOUNT ON;

    IF @as_at IS NULL
        THROW 60060, 'rep.usp_client_as_at: @as_at is required.', 1;

    /* 1. Customer version valid on @as_at, for the customers of the keys asked */
    SELECT v.customer_id, v.customer_name, v.client_id_type, v.crm_managing_id
    INTO #ver
    FROM (
        SELECT dc.customer_id,
               dc.customer_name,
               dc.client_id_type,
               dc.crm_managing_id,
               rn = ROW_NUMBER() OVER (PARTITION BY dc.customer_id
                                       ORDER BY IIF(CAST(dc.effective_from AS date) <= @as_at, 0, 1),
                                                IIF(CAST(dc.effective_from AS date) <= @as_at, dc.effective_from, NULL) DESC,
                                                dc.effective_from,
                                                dc.customer_key DESC)
        FROM rep.dim_customer AS dc
        WHERE dc.customer_id IN (SELECT k.customer_id
                                 FROM #client_as_at AS e
                                 JOIN rep.dim_customer AS k ON k.customer_key = e.customer_key)
    ) AS v
    WHERE v.rn = 1;

    /* 2. CRM / KAM valid on @as_at, one row per CRM id used by those versions */
    SELECT u.old_id, u.crm_code, u.crm_name, u.crm_portfolio, u.crm_sector_code, u.crm_sector,
           u.crm_department_code, u.crm_department
    INTO #crm
    FROM (
        SELECT ur.old_id,
               crm_code            = du.flex_user_code,
               crm_name            = NULLIF(LTRIM(RTRIM(CONCAT(du.first_name, N' ', du.last_name))), N''),
               crm_portfolio       = du.portfolio_type,
               crm_sector_code     = du.sector_branch_code,
               crm_sector          = du.sector_branch,
               crm_department_code = du.department_region_code,
               crm_department      = du.department_region,
               rn                  = ROW_NUMBER() OVER (PARTITION BY ur.old_id
                                                        ORDER BY du.effective_from DESC, du.flex_user_code)
        FROM ref.user_rel AS ur
        JOIN rep.dim_user AS du ON du.flex_user_code = ur.flex_user_code
                               AND @as_at BETWEEN du.effective_from AND du.effective_to
        WHERE ur.old_id IN (SELECT crm_managing_id FROM #ver)
    ) AS u
    WHERE u.rn = 1;

    /* 3. Fill the caller's table */
    UPDATE e
    SET customer_name       = LEFT(v.customer_name, 400),
        client_id_type      = LEFT(v.client_id_type, 50),
        crm_code            = LEFT(c.crm_code, 50),
        crm_name            = LEFT(c.crm_name, 400),
        crm_portfolio       = LEFT(c.crm_portfolio, 100),
        crm_sector_code     = LEFT(c.crm_sector_code, 100),
        crm_sector          = LEFT(c.crm_sector, 400),
        crm_department_code = LEFT(c.crm_department_code, 100),
        crm_department      = LEFT(c.crm_department, 400)
    FROM #client_as_at AS e
    JOIN rep.dim_customer AS k ON k.customer_key = e.customer_key
    LEFT JOIN #ver AS v ON v.customer_id = k.customer_id
    LEFT JOIN #crm AS c ON c.old_id = v.crm_managing_id;
END;

GO
--#END [rep].[usp_client_as_at]

--#BEGIN [rep].[usp_report_access_banner] | SQL_STORED_PROCEDURE | modified 2026-10-07 11:04:47 | chars 2028 | sha256 D6B470E640BE74BBBF2E239129626B82F3896942B0A60E145DEA317F6B406AC5
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE   PROCEDURE rep.usp_report_access_banner
    @ReportCode     VARCHAR(60),
    @SsrsUserName   NVARCHAR(128) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    EXEC sec.usp_begin_report_session @report_code    = @ReportCode,
                                      @ssrs_user_name = @SsrsUserName,
                                      @write_log      = 0;

    DECLARE @flex VARCHAR(50) = (SELECT TOP (1) me.flex_user_code FROM sec.fn_current_employee() AS me);
    DECLARE @report_active BIT =
        CASE WHEN EXISTS (SELECT 1 FROM sec.report AS p
                          WHERE p.report_code = @ReportCode AND p.is_active = 1)
             THEN 1 ELSE 0 END;

    SELECT x.AccessLevel,
           x.DecisionReason,
           CASE x.DecisionReason
               WHEN 'NO_IDENTITY'           THEN N'Your account could not be matched to an employee record. Contact the BI team.'
               WHEN 'UNKNOWN_REPORT'        THEN N'This report is not registered in the security layer. Contact the BI team.'
               WHEN 'NOT_PROVISIONED'       THEN N'Your access to this report has not been provisioned yet. Try again after the next refresh.'
               WHEN 'EXCLUDED_BY_DENY_RULE' THEN N'Your department is excluded from this report.'
               WHEN 'NO_MATCHING_RULE'      THEN N'You do not have access to this report. Request access through the report owner.'
           END AS UserMessage
    FROM (
        SELECT CAST(ISNULL(ua.access_level, 'NONE') AS VARCHAR(20)) AS AccessLevel,
               CAST(CASE WHEN @flex IS NULL          THEN 'NO_IDENTITY'
                         WHEN @report_active = 0     THEN 'UNKNOWN_REPORT'
                         WHEN ua.flex_user_code IS NULL THEN 'NOT_PROVISIONED'
                         ELSE ua.decision_reason
                    END AS VARCHAR(40)) AS DecisionReason
        FROM   (SELECT 1 AS one) AS d
        LEFT   JOIN sec.user_access AS ua
               ON  ua.flex_user_code = @flex
               AND ua.report_code    = @ReportCode
    ) AS x;
END;

GO
--#END [rep].[usp_report_access_banner]

--#BEGIN [rep].[usp_rpt_active_clients] | SQL_STORED_PROCEDURE | modified 2026-12-18 16:32:49 | chars 42413 | sha256 60E8F3AED2B66E25F3512A63014FB0071E4F948D6A618016DCA15F4592410B81
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO





CREATE     PROCEDURE [rep].[usp_rpt_active_clients]
    @Report         VARCHAR(30),                 -- see the list above
    @rpt_date       DATE           = NULL,       -- Active / Inactive reports; Non Individuals (optional)
    @date           DATE           = NULL,       -- Junior Premium Dashboard
    @eomDate        DATE           = NULL,       -- Risk to Inactivate Customers
    @SsrsUserName   NVARCHAR(128)  = NULL        -- =User!UserID
AS
BEGIN
    SET NOCOUNT ON;

    IF @Report IS NULL
       OR @Report NOT IN ('NON_RETAIL_ACTIVE', 'NON_RETAIL_INACTIVE', 'RETAIL_ACTIVE', 'RETAIL_INACTIVE', 'JUNIOR_REGION',
                          'PREMIUM_REGION', 'JUNIOR_BRANCH', 'PREMIUM_BRANCH', 'NON_INDIVIDUALS', 'RISK_INACTIVE', 'LIST_RPT_DATE', 'LIST_EOM_DATE')
        THROW 60080, 'rep.usp_rpt_active_clients: unknown @Report value.', 1;

    -- One audit row per report run: only each report's first dataset writes it.
    DECLARE @write_log BIT = CASE
                                 WHEN @Report IN ('NON_RETAIL_ACTIVE', 'RETAIL_ACTIVE', 'JUNIOR_REGION', 'NON_INDIVIDUALS', 'RISK_INACTIVE') THEN 1
                                 ELSE 0
                             END;

    EXEC sec.usp_begin_report_session @report_code    = 'RPT_CACT',
                                      @ssrs_user_name = @SsrsUserName,
                                      @write_log      = @write_log;


    /*-- NON_RETAIL_ACTIVE: Active_Inactive Customers - Non Retail / dataset Non_Retail_Active --*/
    IF @Report = 'NON_RETAIL_ACTIVE'
    BEGIN
        /*==========================
        PRO & VSB ACTIVE
        ==========================*/
        SELECT
            NRP,
            NRP_DELTA,
            EMRI,
            Dega_Code,
            Branch_Name,
            CRM_Code,
            Dega_CRM,
            CRM_Name,
            CASE
                WHEN DT_HAPJE LIKE '%M'
                    THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME), 120)
                ELSE CONVERT(DATE, DT_HAPJE, 103)
            END AS Dt_Hapje,
            Tipi_Klientit,
            OBA_CLIENT_TYPE_L2,
            OBA_CLIENT_TYPE_L3,
            CEL,
            Profesioni,
            Gjinia,
            CONVERT(DATE, DATELINDJA, 103) AS Datelindja,
            Mosha,
            Vendelindja,
            CA,
            SA,
            TD,
            LOANS,
            USED_OVD,
            UNUSED_OVD,
            CARDS_USED_CREDIT,
            NR_LC_LG,
            balanca_eur,
            AVG_AMOUNT_EUR,
            Max_Trn_Date,
            LAST_TRN_DT,
            nr_debit_cards,
            OTP_CLIENT_BUSINESS_SEGMENT,
            CAST(SUM(a.CA + a.SA + a.TD + a.LOANS + a.USED_OVD + a.UNUSED_OVD + a.CARDS_USED_CREDIT + NR_LC_LG + nr_debit_cards) AS DECIMAL(5, 0)) AS Total_Open_Products,
            CIF_Status,
            K1,
            K2,
            K3,
            K4,
            rpt_date,
            AKTIVITETI
        FROM
        (
            SELECT
                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE a.NRP
                END AS NRP,
                ISNULL(NRP_DELTA, '') AS NRP_DELTA,
                DEGA_CODE,
                Branch_Name,
                CRM_CODE,
                DEGA_CRM,
                CRM_NAME,
                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE EMRI
                END AS EMRI,
                DT_HAPJE,
                'Pro vsb' AS Tipi_Klientit,
                CEL,
                PROFESIONI,
                GJINIA,
                DATELINDJA,
                MOSHA,
                Vendelindja,
                CA,
                SA,
                TD,
                LOANS,
                USED_OVD,
                UNUSED_OVD,
                CARDS_USED_CREDIT,
                NR_LC_LG,
                ISNULL(nr_debit_cards, 0) AS nr_debit_cards,
                balanca_eur,
                AVG_AMOUNT_EUR,
                ISNULL(K1_VSB_PRO, 0) AS K1,
                ISNULL(K2_VSB_PRO, 0) AS K2,
                ISNULL(K3_VSB_PRO, 0) AS K3,
                ISNULL(K4_VSB_PRO, 0) AS K4,
                CIF_STATUS,
                a.rpt_date,
                Max_Trn_Date,
                LAST_TRN_DT,
                a.OBA_CLIENT_TYPE_L2,
                a.OBA_CLIENT_TYPE_L3,
                a.OTP_CLIENT_BUSINESS_SEGMENT,
                a.AKTIVITETI
            FROM [rpt].[vw_daily_active_clients_Secured] a
            LEFT JOIN [ref].[DimMappClient] b
                ON b.ID COLLATE SQL_Latin1_General_CP1_CI_AS = a.ClientTypeId
            WHERE [F_KLIENTI_AKTIV_PRO_VSB] = 1
              AND [F_KLIENTI_NON_RETAIL_PRO_VSB] = 1
              AND a.rpt_date = @rpt_date
        ) a
        GROUP BY
            NRP, NRP_DELTA, DEGA_CODE, Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME,
            EMRI, DT_HAPJE, Tipi_Klientit, OBA_CLIENT_TYPE_L2, OBA_CLIENT_TYPE_L3,
            CEL, PROFESIONI, GJINIA, DATELINDJA, MOSHA, Vendelindja,
            CA, SA, TD, LOANS, USED_OVD, UNUSED_OVD, CARDS_USED_CREDIT,
            NR_LC_LG, balanca_eur, AVG_AMOUNT_EUR,
            K1, K2, K3, K4, CIF_STATUS, rpt_date,
            Max_Trn_Date, LAST_TRN_DT, nr_debit_cards,
            OTP_CLIENT_BUSINESS_SEGMENT, AKTIVITETI

        UNION ALL

        /*==========================
        BUSINESS ACTIVE
        ==========================*/
        SELECT
            NRP,
            NRP_DELTA,
            EMRI,
            Dega_Code,
            Branch_Name,
            CRM_Code,
            Dega_CRM,
            CRM_Name,
            CASE
                WHEN DT_HAPJE LIKE '%M'
                    THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME), 120)
                ELSE CONVERT(DATE, DT_HAPJE, 103)
            END AS Dt_Hapje,
            Tipi_Klientit,
            OBA_CLIENT_TYPE_L2,
            OBA_CLIENT_TYPE_L3,
            CEL,
            Profesioni,
            Gjinia,
            CONVERT(DATE, DATELINDJA, 103) AS Datelindja,
            Mosha,
            Vendelindja,
            CA,
            SA,
            TD,
            LOANS,
            USED_OVD,
            UNUSED_OVD,
            CARDS_USED_CREDIT,
            NR_LC_LG,
            balanca_eur,
            AVG_AMOUNT_EUR,
            Max_Trn_Date,
            LAST_TRN_DT,
            nr_debit_cards,
            OTP_CLIENT_BUSINESS_SEGMENT,
            CAST(SUM(a.CA + a.SA + a.TD + a.LOANS + a.USED_OVD + a.UNUSED_OVD + a.CARDS_USED_CREDIT + NR_LC_LG + nr_debit_cards) AS DECIMAL(5, 0)) AS Total_Open_Products,
            CIF_Status,
            K1,
            K2,
            K3,
            K4,
            rpt_date,
            AKTIVITETI
        FROM
        (
            SELECT
                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE a.NRP
                END AS NRP,
                ISNULL(NRP_DELTA, '') AS NRP_DELTA,
                DEGA_CODE,
                Branch_Name,
                CRM_CODE,
                DEGA_CRM,
                CRM_NAME,
                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE EMRI
                END AS EMRI,
                DT_HAPJE,
                'Business' AS Tipi_Klientit,
                CEL,
                PROFESIONI,
                GJINIA,
                DATELINDJA,
                MOSHA,
                Vendelindja,
                CA,
                SA,
                TD,
                LOANS,
                USED_OVD,
                UNUSED_OVD,
                CARDS_USED_CREDIT,
                NR_LC_LG,
                ISNULL(nr_debit_cards, 0) AS nr_debit_cards,
                balanca_eur,
                AVG_AMOUNT_EUR,
                AKTIVITETI,
                CIF_STATUS,
                a.rpt_date,
                Max_Trn_Date,
                LAST_TRN_DT,
                a.OBA_CLIENT_TYPE_L2          COLLATE SQL_Latin1_General_CP1_CI_AS AS OBA_CLIENT_TYPE_L2,
                a.OBA_CLIENT_TYPE_L3          COLLATE SQL_Latin1_General_CP1_CI_AS AS OBA_CLIENT_TYPE_L3,
                a.OTP_CLIENT_BUSINESS_SEGMENT COLLATE SQL_Latin1_General_CP1_CI_AS AS OTP_CLIENT_BUSINESS_SEGMENT,
                ISNULL(a.K1_BUSINESS, 0) AS K1,
                ISNULL(K2_BUSINESS, 0)   AS K2,
                ISNULL(K3_BUSINESS, 0)   AS K3,
                ISNULL(K4_BUSINESS, 0)   AS K4
            FROM [rpt].[vw_daily_active_clients_Secured] a
            LEFT JOIN [ref].[DimMappClient] b
                ON b.ID COLLATE SQL_Latin1_General_CP1_CI_AS = a.ClientTypeId
            WHERE [F_KLIENTI_AKTIV_BUSINESS] = 1
              AND [F_KLIENTI_BUSINESS] = 1
              AND a.rpt_date = @rpt_date
        ) a
        GROUP BY
            NRP, NRP_DELTA, DEGA_CODE, Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME,
            EMRI, DT_HAPJE, Tipi_Klientit, OBA_CLIENT_TYPE_L2, OBA_CLIENT_TYPE_L3,
            CEL, PROFESIONI, GJINIA, DATELINDJA, MOSHA, Vendelindja,
            CA, SA, TD, LOANS, USED_OVD, UNUSED_OVD, CARDS_USED_CREDIT,
            NR_LC_LG, balanca_eur, AVG_AMOUNT_EUR,
            CIF_STATUS, rpt_date,
            Max_Trn_Date, LAST_TRN_DT,
            K1, K2, K3, K4,
            nr_debit_cards,
            OTP_CLIENT_BUSINESS_SEGMENT,
            AKTIVITETI
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- NON_RETAIL_INACTIVE: Active_Inactive Customers - Non Retail / dataset Non_Retail_Inactive --*/
    IF @Report = 'NON_RETAIL_INACTIVE'
    BEGIN
        ;WITH previous_month AS
        (
            SELECT MAX(DateId) AS previous_rpt_date
            FROM [ref].[Date]
            WHERE IsEoMWorkDay = 1
              AND DateId >= DATEADD(MONTH, -2, DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1))   -- was: DateId < GETDATE() AND MONTH(DateId) = MONTH(GETDATE()) - 2
              AND DateId <  DATEADD(MONTH, -1, DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1))
        )

        /*====================================================
            PRO & VSB INACTIVE
        ====================================================*/
        SELECT
            NRP,
            NRP_DELTA,
            EMRI,
            DEGA_CODE,
            Branch_Name,
            CRM_CODE,
            DEGA_CRM,
            CRM_NAME,
            CASE
                WHEN DT_HAPJE LIKE '%M'
                    THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME), 120)
                ELSE CONVERT(DATE, DT_HAPJE, 103)
            END AS DT_HAPJE,
            Tipi_Klientit,
            a.OBA_CLIENT_TYPE_L2,
            a.OBA_CLIENT_TYPE_L3,
            CEL,
            PROFESIONI,
            GJINIA,
            DATELINDJA,
            MOSHA,
            Vendlindja,
            CA,
            SA,
            TD,
            LOANS,
            USED_OVD,
            UNUSED_OVD,
            CARDS_USED_CREDIT,
            NR_LC_LG,
            Max_Trn_Date,
            LAST_TRN_DT,
            balanca_eur,
            AVG_AMOUNT_EUR,
            nr_debit_cards,
            OTP_CLIENT_BUSINESS_SEGMENT,
            CAST(SUM(a.CA + a.SA + a.TD + a.LOANS + a.USED_OVD + a.UNUSED_OVD + a.CARDS_USED_CREDIT + NR_LC_LG + nr_debit_cards) AS DECIMAL(5, 0)) AS Total_Open_Products,
            K1,
            K2,
            K3,
            K4,
            CIF_Status,
            rpt_date,
            AKTIVITETI
        FROM
        (
            SELECT
                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE inac.NRP
                END AS NRP,

                ISNULL(NRP_DELTA, '') AS NRP_DELTA,
                inac.DEGA_CODE,
                Branch_Name,
                inac.CRM_CODE,
                inac.DEGA_CRM,
                inac.CRM_NAME,

                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE inac.EMRI
                END AS EMRI,

                inac.DT_HAPJE,
                'Pro vsb' AS Tipi_Klientit,
                inac.CEL,
                inac.PROFESIONI,
                inac.GJINIA,
                CONVERT(DATE, inac.DATELINDJA, 103) AS DATELINDJA,
                inac.MOSHA,
                inac.VENDELINDJA AS Vendlindja,
                inac.CA,
                inac.SA,
                inac.TD,
                inac.LOANS,
                inac.USED_OVD,
                ISNULL(nr_debit_cards, 0) AS nr_debit_cards,
                inac.UNUSED_OVD,
                inac.CARDS_USED_CREDIT,
                inac.NR_LC_LG,
                inac.CIF_STATUS,
                inac.rpt_date,
                inac.OBA_CLIENT_TYPE_L3,
                inac.OBA_CLIENT_TYPE_L2,
                ISNULL(ac.K1, 0) AS K1,
                ISNULL(ac.K2, 0) AS K2,
                ISNULL(ac.K3, 0) AS K3,
                ISNULL(ac.K4, 0) AS K4,
                Max_Trn_Date,
                LAST_TRN_DT,
                inac.balanca_eur,
                AVG_AMOUNT_EUR,
                inac.OTP_CLIENT_BUSINESS_SEGMENT,
                AKTIVITETI
            FROM [rpt].[vw_daily_active_clients_Secured] inac
            LEFT JOIN [ref].[DimMappClient] b
                ON b.ID COLLATE SQL_Latin1_General_CP1_CI_AS = inac.ClientTypeId
            LEFT JOIN
            (
                SELECT DISTINCT
                    nrp,
                    ISNULL(K1_VSB_PRO, 0) AS K1,
                    ISNULL(K2_VSB_PRO, 0) AS K2,
                    ISNULL(K3_VSB_PRO, 0) AS K3,
                    ISNULL(K4_VSB_PRO, 0) AS K4
                FROM [rpt].[vw_daily_active_clients_Secured]
                WHERE F_KLIENTI_AKTIV_PRO_VSB = 1
                  AND F_KLIENTI_NON_RETAIL_PRO_VSB = 1
                  AND rpt_date = (SELECT previous_rpt_date FROM previous_month)
            ) ac
                ON inac.nrp = ac.nrp
            WHERE inac.F_KLIENTI_AKTIV_PRO_VSB = 0
              AND inac.F_KLIENTI_NON_RETAIL_PRO_VSB = 1
              AND inac.rpt_date = @rpt_date
        ) a
        GROUP BY
            NRP, NRP_DELTA, DEGA_CODE, Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME,
            EMRI, DT_HAPJE, Tipi_Klientit, a.OBA_CLIENT_TYPE_L2, a.OBA_CLIENT_TYPE_L3,
            CEL, PROFESIONI, GJINIA, DATELINDJA, MOSHA, Vendlindja,
            CA, SA, TD, LOANS, USED_OVD, UNUSED_OVD, CARDS_USED_CREDIT,
            NR_LC_LG, K1, K2, K3, K4, CIF_STATUS, rpt_date,
            Max_Trn_Date, LAST_TRN_DT, balanca_eur, AVG_AMOUNT_EUR,
            nr_debit_cards, OTP_CLIENT_BUSINESS_SEGMENT, AKTIVITETI

        UNION ALL

        /*====================================================
            BUSINESS INACTIVE
        ====================================================*/
        SELECT
            NRP,
            NRP_DELTA,
            EMRI,
            Dega_Code,
            Branch_Name,
            CRM_Code,
            Dega_CRM,
            CRM_Name,
            CASE
                WHEN DT_HAPJE LIKE '%M'
                    THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME), 120)
                ELSE CONVERT(DATE, DT_HAPJE, 103)
            END AS Dt_Hapje,
            Tipi_Klientit,
            OBA_CLIENT_TYPE_L2,
            OBA_CLIENT_TYPE_L3,
            CEL,
            Profesioni,
            Gjinia,
            CONVERT(DATE, DATELINDJA, 103) AS Datelindja,
            Mosha,
            Vendelindja,
            CA,
            SA,
            TD,
            LOANS,
            USED_OVD,
            UNUSED_OVD,
            CARDS_USED_CREDIT,
            NR_LC_LG,
            Max_Trn_Date,
            LAST_TRN_DT,
            balanca_eur,
            AVG_AMOUNT_EUR,
            nr_debit_cards,
            OTP_CLIENT_BUSINESS_SEGMENT,
            CAST(SUM(a.CA + a.SA + a.TD + a.LOANS + a.USED_OVD + a.UNUSED_OVD + a.CARDS_USED_CREDIT + NR_LC_LG + nr_debit_cards) AS DECIMAL(5, 0)) AS Total_Open_Products,
            K1,
            K2,
            K3,
            K4,
            CIF_Status,
            rpt_date,
            AKTIVITETI
        FROM
        (
            SELECT
                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE a.NRP
                END AS NRP,

                ISNULL(NRP_DELTA, '') AS NRP_DELTA,
                DEGA_CODE,
                Branch_Name,
                CRM_CODE,
                DEGA_CRM,
                CRM_NAME,

                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE a.EMRI
                END AS EMRI,

                DT_HAPJE,
                'Business' AS Tipi_Klientit,
                CEL,
                PROFESIONI,
                GJINIA,
                DATELINDJA,
                MOSHA,
                Vendelindja,
                CA,
                SA,
                TD,
                LOANS,
                USED_OVD,
                UNUSED_OVD,
                CARDS_USED_CREDIT,
                NR_LC_LG,
                ISNULL(nr_debit_cards, 0) AS nr_debit_cards,
                balanca_eur,
                AVG_AMOUNT_EUR,
                AKTIVITETI,
                CIF_STATUS,
                a.rpt_date,
                Max_Trn_Date,
                LAST_TRN_DT,
                a.OBA_CLIENT_TYPE_L2,
                a.OBA_CLIENT_TYPE_L3,
                a.OTP_CLIENT_BUSINESS_SEGMENT,
                ISNULL(a.K1_BUSINESS, 0) AS K1,
                ISNULL(a.K2_BUSINESS, 0) AS K2,
                ISNULL(a.K3_BUSINESS, 0) AS K3,
                ISNULL(a.K4_BUSINESS, 0) AS K4
            FROM [rpt].[vw_daily_active_clients_Secured] a
            LEFT JOIN [ref].[DimMappClient] b
                ON b.ID COLLATE SQL_Latin1_General_CP1_CI_AS = a.ClientTypeId
            WHERE F_KLIENTI_AKTIV_BUSINESS = 0
              AND F_KLIENTI_BUSINESS = 1
              AND a.rpt_date = @rpt_date
        ) a
        GROUP BY
            NRP, NRP_DELTA, DEGA_CODE, Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME,
            EMRI, DT_HAPJE, Tipi_Klientit, OBA_CLIENT_TYPE_L2, OBA_CLIENT_TYPE_L3,
            CEL, PROFESIONI, GJINIA, DATELINDJA, MOSHA, Vendelindja,
            CA, SA, TD, LOANS, USED_OVD, UNUSED_OVD, CARDS_USED_CREDIT,
            NR_LC_LG, balanca_eur, AVG_AMOUNT_EUR,
            Max_Trn_Date, LAST_TRN_DT, nr_debit_cards,
            OTP_CLIENT_BUSINESS_SEGMENT,
            K1, K2, K3, K4,
            CIF_STATUS, rpt_date, AKTIVITETI
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- RETAIL_ACTIVE: Active_InActive Customers - Retail / dataset Retail_Active --*/
    IF @Report = 'RETAIL_ACTIVE'
    BEGIN
        SELECT
            NRP,
            NRP_DELTA,
            EMRI,
            Dega_Code,
            Branch_Name,
            CRM_Code,
            Dega_CRM,
            CRM_Name,
            CASE
                WHEN DT_HAPJE LIKE '%M'
                    THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME), 120)
                ELSE CONVERT(DATE, dt_hapje, 103)
            END AS Dt_Hapje,
            Tipi_Klientit,
            OBA_CLIENT_TYPE_L2,
            OBA_CLIENT_TYPE_L3,
            CEL,
            Profesioni,
            Gjinia,
            CONVERT(DATE, DATELINDJA, 103) AS Datelindja,
            Mosha,
            Vendelindja AS Vendlindja,
            CA,
            SA,
            TD,
            LOANS,
            USED_OVD,
            ISNULL(dif, 0) AS dif,
            UNUSED_OVD,
            CARDS_USED_CREDIT,
            NR_LC_LG,
            balanca_eur,
            AVG_AMOUNT_EUR,
            Max_Trn_Date,
            LAST_TRN_DT,
            nr_debit_cards,
            OTP_CLIENT_BUSINESS_SEGMENT,
            CAST(SUM(a.CA + a.SA + a.TD + a.LOANS + a.USED_OVD + a.UNUSED_OVD + a.CARDS_USED_CREDIT + NR_LC_LG + nr_debit_cards) AS DECIMAL(5, 0)) AS Total_Open_Products,
            K1,
            K2,
            K3,
            CIF_Status,
            rpt_date
        FROM
        (
            SELECT
                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE a.NRP
                END AS NRP,
                ISNULL(NRP_DELTA, '') AS NRP_DELTA,
                DEGA_CODE,
                Branch_Name,
                CRM_CODE,
                DEGA_CRM,
                CRM_NAME,
                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE EMRI
                END AS EMRI,
                DT_HAPJE,
                'Retail' AS Tipi_Klientit,
                CEL,
                PROFESIONI,
                GJINIA,
                DATELINDJA,
                MOSHA,
                Vendelindja,
                CA,
                SA,
                TD,
                LOANS,
                USED_OVD,
                UNUSED_OVD,
                CARDS_USED_CREDIT,
                NR_LC_LG,
                ISNULL(nr_debit_cards, 0) AS nr_debit_cards,
                balanca_eur,
                AVG_AMOUNT_EUR,
                ISNULL(K1_INDIVID, 0) AS K1,
                ISNULL(K2_INDIVID, 0) AS K2,
                ISNULL(K3_INDIVID, 0) AS K3,
                CIF_STATUS,
                a.rpt_date,
                Max_Trn_Date,
                LAST_TRN_DT,
                a.OTP_CLIENT_BUSINESS_SEGMENT,
                a.OBA_CLIENT_TYPE_L2,
                a.OBA_CLIENT_TYPE_L3,
                DATEDIFF(MONTH, Max_Trn_Date, CAST(a.rpt_date AS DATE)) AS dif
            FROM [rpt].[vw_daily_active_clients_Secured] a
            LEFT JOIN [ref].[DimMappClient] b
                ON b.ID COLLATE SQL_Latin1_General_CP1_CI_AS = a.ClientTypeId
            WHERE [F_RETAIL_CLIENT] = 1
              AND F_KLIENTI_AKTIV_INDIVID = 1
              AND a.rpt_date = @rpt_date
        ) a
        GROUP BY
            NRP, NRP_DELTA, DEGA_CODE, Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME,
            EMRI, DT_HAPJE, Tipi_Klientit, OBA_CLIENT_TYPE_L2, OBA_CLIENT_TYPE_L3,
            CEL, PROFESIONI, GJINIA, DATELINDJA, MOSHA, Vendelindja,
            CA, SA, TD, LOANS, USED_OVD, UNUSED_OVD, CARDS_USED_CREDIT,
            NR_LC_LG, balanca_eur, AVG_AMOUNT_EUR,
            K1, K2, K3, CIF_STATUS, rpt_date,
            Max_Trn_Date, LAST_TRN_DT, nr_debit_cards,
            OTP_CLIENT_BUSINESS_SEGMENT, dif
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- RETAIL_INACTIVE: Active_InActive Customers - Retail / dataset Retail_InActive --*/
    IF @Report = 'RETAIL_INACTIVE'
    BEGIN
        ;

        SELECT
            NRP,
            NRP_DELTA,
            DEGA_CODE,
            Branch_Name,
            CRM_CODE,
            DEGA_CRM,
            CRM_NAME,
            EMRI,
            CASE
                WHEN DT_HAPJE LIKE '%M'
                    THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME), 120)
                ELSE CONVERT(DATE, dt_hapje, 103)
            END AS DT_HAPJE,
            Tipi_Klientit,
            a.OBA_CLIENT_TYPE_L2,
            a.OBA_CLIENT_TYPE_L3,
            CEL,
            PROFESIONI,
            GJINIA,
            DATELINDJA,
            MOSHA,
            Vendlindja,
            CA,
            SA,
            TD,
            LOANS,
            USED_OVD,
            ISNULL(dif, 0) AS dif,
            UNUSED_OVD,
            CARDS_USED_CREDIT,
            NR_LC_LG,
            Max_Trn_Date,
            LAST_TRN_DT,
            balanca_eur,
            AVG_AMOUNT_EUR,
            nr_debit_cards,
            OTP_CLIENT_BUSINESS_SEGMENT,
            CAST(SUM(a.CA + a.SA + a.TD + a.LOANS + a.USED_OVD + a.UNUSED_OVD + a.CARDS_USED_CREDIT + NR_LC_LG + nr_debit_cards) AS DECIMAL(5, 0)) AS Total_OpenProducts,
            K1,
            K2,
            K3,
            CIF_Status,
            rpt_date
        FROM
        (
            SELECT
                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE inac.NRP
                END AS NRP,

                ISNULL(NRP_DELTA, '') AS NRP_DELTA,
                inac.DEGA_CODE,
                Branch_Name,
                inac.CRM_CODE,
                inac.DEGA_CRM,
                inac.CRM_NAME,

                CASE
                    WHEN b.CBS_CUSTOMER_CATEGORY = '3' THEN 'Staff'
                    WHEN b.CBS_CUSTOMER_CATEGORY = '5' THEN 'PB'
                    ELSE inac.EMRI
                END AS EMRI,

                inac.DT_HAPJE,
                'Retail' AS Tipi_Klientit,
                inac.CEL,
                inac.PROFESIONI,
                inac.GJINIA,
                CONVERT(DATE, inac.DATELINDJA, 103) AS DATELINDJA,
                inac.MOSHA,
                inac.VENDELINDJA AS Vendlindja,
                inac.CA,
                inac.SA,
                inac.TD,
                inac.LOANS,
                inac.USED_OVD,
                ISNULL(nr_debit_cards, 0) AS nr_debit_cards,
                inac.UNUSED_OVD,
                inac.CARDS_USED_CREDIT,
                inac.NR_LC_LG,
                inac.CIF_STATUS,
                inac.rpt_date,
                inac.OBA_CLIENT_TYPE_L3,
                inac.OBA_CLIENT_TYPE_L2,
                ISNULL(inac.K1_INDIVID, 0) AS K1,
                ISNULL(inac.K2_INDIVID, 0) AS K2,
                ISNULL(inac.K3_INDIVID, 0) AS K3,
                Max_Trn_Date,
                LAST_TRN_DT,
                inac.balanca_eur,
                AVG_AMOUNT_EUR,
                inac.OTP_CLIENT_BUSINESS_SEGMENT,
                DATEDIFF(MONTH, Max_Trn_Date, CAST(inac.rpt_date AS DATE)) AS dif
            FROM [rpt].[vw_daily_active_clients_Secured] inac
            LEFT JOIN [ref].[DimMappClient] b
                ON b.ID COLLATE SQL_Latin1_General_CP1_CI_AS = inac.ClientTypeId
           
            WHERE inac.F_KLIENTI_AKTIV_INDIVID = 0
              AND inac.F_RETAIL_CLIENT = 1
              AND inac.rpt_date = @rpt_date /*current month*/
        ) a
        GROUP BY
            NRP, NRP_DELTA, DEGA_CODE, Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME,
            EMRI, DT_HAPJE, Tipi_Klientit, a.OBA_CLIENT_TYPE_L2, a.OBA_CLIENT_TYPE_L3,
            CEL, PROFESIONI, GJINIA, DATELINDJA, MOSHA, Vendlindja,
            CA, SA, TD, LOANS, USED_OVD, UNUSED_OVD, CARDS_USED_CREDIT,
            NR_LC_LG, K1, K2, K3, CIF_STATUS, rpt_date,
            Max_Trn_Date, LAST_TRN_DT, balanca_eur, AVG_AMOUNT_EUR,
            nr_debit_cards, OTP_CLIENT_BUSINESS_SEGMENT, dif
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- JUNIOR_REGION: Junior Premium Dashboard / dataset Junior_region --*/
    IF @Report = 'JUNIOR_REGION'
    BEGIN
        ;WITH RefDates AS
        (
            SELECT
                MAX(CASE
                        WHEN IsWorkDay = 1
                         AND MonthId = 12
                         AND YearId = YEAR(DATEADD(YEAR, -1, @date))
                        THEN DateID
                    END) AS EOY_date,

                MAX(CASE
                        WHEN IsWorkDay = 1
                         AND IsEoMWorkDay = 1
                         AND DateId < @date
                        THEN DateId
                    END) AS prev_EOM_Date,

                CAST(@date AS DATE) AS curr_date
            FROM [ref].[date]
        ),

        FilteredClients AS
        (
            SELECT
                a.nrp,
                a.rpt_date,
                CASE b.record_status
                    WHEN 'C' THEN b.transferred_branch_code
                    ELSE b.branch_code
                END AS DEGA_CODE,
                CASE b.record_status
                    WHEN 'C' THEN b.region_code
                    ELSE b.region_code
                END AS RegionId,
                CASE b.record_status
                    WHEN 'C' THEN b.region_name
                    ELSE b.region_name
                END AS Region
            FROM [rpt].[vw_daily_active_clients_Secured] a
            LEFT JOIN ref.branches b
                ON b.branch_code = a.DEGA_CODE
               AND b.is_current = 1
               AND b.branch_code NOT IN ('000', '999')
            WHERE a.F_RETAIL_CLIENT = 1
              AND a.F_KLIENTI_AKTIV_INDIVID = 1
              AND a.mosha BETWEEN 0 AND 29
        ),

        Agg AS
        (
            SELECT
                fc.RegionId,

                SUM(CASE WHEN fc.rpt_date = rd.EOY_date      THEN 1 ELSE 0 END) AS eoy_stock,
                SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 ELSE 0 END) AS previous_stock,
                SUM(CASE WHEN fc.rpt_date = rd.curr_date     THEN 1 ELSE 0 END) AS current_stock

            FROM FilteredClients fc
            CROSS JOIN RefDates rd
            GROUP BY fc.RegionId
        )

        SELECT
            CAST(YEAR(rd.EOY_date) AS NVARCHAR) AS year,
            br.region_name AS Region,

            ISNULL(a.eoy_stock, 0)      AS eoy_stock,
            ISNULL(a.previous_stock, 0) AS previous_stock,
            ISNULL(a.current_stock, 0)  AS current_stock,

            ISNULL(a.current_stock, 0) - ISNULL(a.previous_stock, 0) AS growth_prv,
            ISNULL(a.current_stock, 0) - ISNULL(a.eoy_stock, 0)      AS growth_eoy

        FROM RefDates rd
        CROSS JOIN
        (
            SELECT DISTINCT
                region_code,
                region_name
            FROM [ref].branches
            WHERE branch_code NOT IN ('000', '999')
        ) br
        LEFT JOIN Agg a
            ON br.region_code = a.RegionId
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- PREMIUM_REGION: Junior Premium Dashboard / dataset Premium_region --*/
    IF @Report = 'PREMIUM_REGION'
    BEGIN
        ;WITH RefDates AS
        (
            SELECT
                MAX(CASE
                        WHEN IsWorkDay = 1
                         AND MonthId = 12
                         AND YearId = YEAR(DATEADD(YEAR, -1, @date))
                        THEN DateID
                    END) AS EOY_date,

                MAX(CASE
                        WHEN IsWorkDay = 1
                         AND IsEoMWorkDay = 1
                         AND DateId < @date
                        THEN DateId
                    END) AS prev_EOM_Date,

                CAST(@date AS DATE) AS curr_date
            FROM [ref].[date]
        ),

        FilteredClients AS
        (
            SELECT
                a.nrp,
                a.rpt_date,
                CASE b.record_status
                    WHEN 'C' THEN b.transferred_branch_code
                    ELSE b.branch_code
                END AS DEGA_CODE,
                CASE b.record_status
                    WHEN 'C' THEN b.region_code
                    ELSE b.region_code
                END AS RegionId,
                CASE b.record_status
                    WHEN 'C' THEN b.region_name
                    ELSE b.region_name
                END AS Region
            FROM [rpt].[vw_daily_active_clients_Secured] a
            LEFT JOIN ref.branches b
                ON b.branch_code = a.DEGA_CODE
               AND b.is_current = 1
               AND b.branch_code NOT IN ('000', '999')
            WHERE a.F_RETAIL_CLIENT = 1
              AND a.F_KLIENTI_AKTIV_INDIVID = 1
              AND a.OTP_CLIENT_BUSINESS_SEGMENT_CODE = '9'
        ),

        Agg AS
        (
            SELECT
                fc.RegionId,

                SUM(CASE WHEN fc.rpt_date = rd.EOY_date      THEN 1 ELSE 0 END) AS eoy_stock,
                SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 ELSE 0 END) AS previous_stock,
                SUM(CASE WHEN fc.rpt_date = rd.curr_date     THEN 1 ELSE 0 END) AS current_stock

            FROM FilteredClients fc
            CROSS JOIN RefDates rd
            GROUP BY fc.RegionId
        )

        SELECT
            CAST(YEAR(rd.EOY_date) AS NVARCHAR) AS year,
            br.region_name AS Region,

            ISNULL(a.eoy_stock, 0)      AS eoy_stock,
            ISNULL(a.previous_stock, 0) AS previous_stock,
            ISNULL(a.current_stock, 0)  AS current_stock,

            ISNULL(a.current_stock, 0) - ISNULL(a.previous_stock, 0) AS growth_prv,
            ISNULL(a.current_stock, 0) - ISNULL(a.eoy_stock, 0)      AS growth_eoy

        FROM RefDates rd
        CROSS JOIN
        (
            SELECT DISTINCT
                region_code,
                region_name
            FROM [ref].branches
            WHERE branch_code NOT IN ('000', '999')
        ) br
        LEFT JOIN Agg a
            ON br.region_code = a.RegionId
        ORDER BY region_name DESC
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- JUNIOR_BRANCH: Junior Premium Dashboard / dataset Junior_branch --*/
    IF @Report = 'JUNIOR_BRANCH'
    BEGIN
        ;WITH RefDates AS
        (
            SELECT
                (
                    SELECT MAX(DateID)
                    FROM [ref].[date]
                    WHERE IsWorkDay = 1
                      AND MonthId = 12
                      AND YearId = YEAR(DATEADD(YEAR, -1, @date))
                ) AS EOY_date,          -- Data e fundit e vitit të kaluar
                (
                    SELECT MAX(DateId)
                    FROM [ref].[date]
                    WHERE IsWorkDay = 1
                      AND IsEoMWorkDay = 1
                      AND DateId < @date
                ) AS prev_EOM_Date,     -- Fundi i muajit paraardhës
                CAST(@date AS DATE) AS curr_date   -- Muaji raportues
        ),

        FilteredClients AS
        (
            SELECT
                a.nrp,
                a.rpt_date,
                CASE b.record_status
                    WHEN 'C' THEN b.transferred_branch_code
                    ELSE b.branch_code
                END AS BranchId,
                CASE b.record_status
                    WHEN 'C' THEN b.branch_name
                    ELSE b.branch_name
                END AS branch_name
            FROM [rpt].[vw_daily_active_clients_Secured] a
            LEFT JOIN ref.branches b
                ON b.branch_code = a.DEGA_CODE
               AND b.is_current = 1
               AND b.branch_code NOT IN ('000', '999')
            WHERE a.F_RETAIL_CLIENT = 1
              AND a.F_KLIENTI_AKTIV_INDIVID = 1
              AND a.mosha BETWEEN 0 AND 29
        )

        SELECT
            CAST(YEAR(rd.EOY_date) AS NVARCHAR) AS year,
            COALESCE(fc.branch_name, br.branch_name) AS branch,
            ISNULL(SUM(CASE WHEN fc.rpt_date = rd.EOY_date      THEN 1 END), 0) AS eoy_stock,
            ISNULL(SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 END), 0) AS previous_stock,
            ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date     THEN 1 END), 0) AS current_stock,
            ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date     THEN 1 END), 0)
              - ISNULL(SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 END), 0) AS growth_prv,
            ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date     THEN 1 END), 0)
              - ISNULL(SUM(CASE WHEN fc.rpt_date = rd.EOY_date  THEN 1 END), 0) AS growth_eoy
        FROM RefDates rd
        CROSS JOIN
        (
            SELECT DISTINCT
                branch_code,
                branch_name
            FROM [ref].branches
            WHERE branch_code NOT IN ('000', '999')
        ) br
        LEFT JOIN FilteredClients fc
            ON fc.BranchId = br.branch_code
        GROUP BY
            COALESCE(fc.branch_name, br.branch_name),
            rd.EOY_date
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- PREMIUM_BRANCH: Junior Premium Dashboard / dataset Premium_branch --*/
    IF @Report = 'PREMIUM_BRANCH'
    BEGIN
        ;WITH RefDates AS
        (
            SELECT
                (
                    SELECT MAX(DateID)
                    FROM [ref].[date]
                    WHERE IsWorkDay = 1
                      AND MonthId = 12
                      AND YearId = YEAR(DATEADD(YEAR, -1, @date))
                ) AS EOY_date,          -- Data e fundit e vitit të kaluar
                (
                    SELECT MAX(DateId)
                    FROM [ref].[date]
                    WHERE IsWorkDay = 1
                      AND IsEoMWorkDay = 1
                      AND DateId < @date
                ) AS prev_EOM_Date,     -- Fundi i muajit paraardhës
                CAST(@date AS DATE) AS curr_date   -- Muaji raportues
        ),

        FilteredClients AS
        (
            SELECT
                a.nrp,
                a.rpt_date,
                CASE b.record_status
                    WHEN 'C' THEN b.transferred_branch_code
                    ELSE b.branch_code
                END AS BranchId,
                CASE b.record_status
                    WHEN 'C' THEN b.branch_name
                    ELSE b.branch_name
                END AS branch_name
            FROM [rpt].[vw_daily_active_clients_Secured] a
            LEFT JOIN ref.branches b
                ON b.branch_code = a.DEGA_CODE
               AND b.is_current = 1
               AND b.branch_code NOT IN ('000', '999')
            WHERE a.F_RETAIL_CLIENT = 1
              AND a.F_KLIENTI_AKTIV_INDIVID = 1
              AND a.OTP_CLIENT_BUSINESS_SEGMENT_CODE = '9'
        )

        SELECT
            CAST(YEAR(rd.EOY_date) AS NVARCHAR) AS year,
            COALESCE(fc.branch_name, br.branch_name) AS branch,
            ISNULL(SUM(CASE WHEN fc.rpt_date = rd.EOY_date      THEN 1 END), 0) AS eoy_stock,
            ISNULL(SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 END), 0) AS previous_stock,
            ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date     THEN 1 END), 0) AS current_stock,
            ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date     THEN 1 END), 0)
              - ISNULL(SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 END), 0) AS growth_prv,
            ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date     THEN 1 END), 0)
              - ISNULL(SUM(CASE WHEN fc.rpt_date = rd.EOY_date  THEN 1 END), 0) AS growth_eoy
        FROM RefDates rd
        CROSS JOIN
        (
            SELECT DISTINCT
                branch_code,
                branch_name
            FROM [ref].branches
            WHERE branch_code NOT IN ('000', '999')
        ) br
        LEFT JOIN FilteredClients fc
            ON fc.BranchId = br.branch_code
        GROUP BY
            COALESCE(fc.branch_name, br.branch_name),
            rd.EOY_date
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- NON_INDIVIDUALS: Non Individuals With Product / dataset Klienti_Aktiv_Daily --*/
    IF @Report = 'NON_INDIVIDUALS'
    BEGIN
        SELECT
            ci.RPT_DATE,
            ci.CUSTOMER_NO,
            ci.Full_name_company,
            c.TIPI_KLIENTIT,
            ci.NIPT AS NIPT_NIUS,
            c.AKTIVITETI,
            ci.SEKTORI_EKONOMIK_PUNEDHENESIT_NACE,
            ci.LEGAL_FORM_OF_COMPANY,
            ci.CLASIFIC,
            ci.MOBILE_NUMBER,
            ci.E_MAIL,
            ci.LEGAL_REPRESENTATION,
            ci.LEGAL_REPRESENTATION_NAME,
            ci.ADDRESS_OF_COMPANY
        FROM [rpt].[vw_daily_active_clients_Secured] c
        INNER JOIN [dbo].[Client_Detailed_Information] ci
            ON ci.CUSTOMER_NO COLLATE SQL_Latin1_General_CP1_CI_AS = c.NRP
           AND c.rpt_date = ci.RPT_DATE
        WHERE c.TIPI_KLIENTIT <> 'i'
          AND (CIF_STATUS = 'OPEN' OR CIF_STATUS = 'O')
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- RISK_INACTIVE: Risk to Inactivate Customers / dataset DataSet1 --*/
    IF @Report = 'RISK_INACTIVE'
    BEGIN
        SELECT A.*
        FROM
        (
            SELECT
                NRP AS Customer_ID,
                DEGA_CODE,
                Emri AS Customer_Name,
                CRM_NAME,
                LAST_TRN_DT,
                CAST(DT_HAPJE AS DATE) AS DT_HAPJE,
                CASE
                    WHEN TIPI_KLIENTIT = 'i'  THEN 'Individ'
                    WHEN TIPI_KLIENTIT = 'pv' THEN 'Pro & VSB'
                    WHEN TIPI_KLIENTIT = 'c'  THEN 'Corporate'
                    ELSE TIPI_KLIENTIT
                END AS TIPI_KLIENTIT,
                CEL,
                MOSHA,
                rpt_date,
                DATENAME(MONTH, LAST_TRN_DT) AS Months_last_trx ----
            FROM [rpt].[vw_daily_active_clients_Secured] c
            LEFT JOIN [ref].[Date] d_rpt
                ON d_rpt.DateId = c.rpt_date
            LEFT JOIN [ref].[Date] d_trn
                ON d_trn.DateId = c.LAST_TRN_DT
            WHERE rpt_date = @eomDate
              AND F_KLIENTI_AKTIV_INDIVID = '1'
              AND K3_INDIVID = '1'
              AND K1_INDIVID = 0
              AND K2_INDIVID = 0
              AND ISNULL(d_trn.YYYYMM, 190001) <=
                  (
                      YEAR(DATEADD(MONTH, -5, c.rpt_date)) * 100
                      + MONTH(DATEADD(MONTH, -5, c.rpt_date))
                  )
        ) A
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- LIST_RPT_DATE: Parameter dataset (rpt_date list) of both Active/Inactive reports --*/
    IF @Report = 'LIST_RPT_DATE'
    BEGIN
        SELECT rpt_date
        FROM [dbo].[retail_pro_vsb_clients_his_flex]
        GROUP BY rpt_date
        ORDER BY rpt_date DESC
        OPTION (RECOMPILE);
        RETURN;
    END;


    /*-- LIST_EOM_DATE: Risk to Inactivate Customers / dataset EomDate (end-of-month date list) --*/
    IF @Report = 'LIST_EOM_DATE'
    BEGIN
        SELECT DISTINCT
            f.rpt_date AS EOMDate
        FROM [dbo].[retail_pro_vsb_clients_his_flex] f
        INNER JOIN [ref].[Date] d
            ON d.DateId = f.rpt_date
        WHERE d.IsEoMWorkDay = 1
        ORDER BY f.rpt_date DESC
        OPTION (RECOMPILE);
        RETURN;
    END;
END;

GO
--#END [rep].[usp_rpt_active_clients]

--#BEGIN [rep].[usp_rpt_deposits_inventory] | SQL_STORED_PROCEDURE | modified 2026-12-09 14:05:26 | chars 13517 | sha256 3322EE2D8A2F97D3D4FF7AB23A46BE12E8D909ECAFA8B25A9D7B90D47645BB4A
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO






CREATE     PROCEDURE [rep].[usp_rpt_deposits_inventory]
    @Report         VARCHAR(30),                 -- see the list above
    @RptDate        DATE           = NULL,       -- every report except NEW_DEPOSITS
    @DateFrom       DATE           = NULL,       -- NEW_DEPOSITS
    @DateTo         DATE           = NULL,       -- NEW_DEPOSITS
    @MainType       NVARCHAR(4000) = NULL,       -- 'CA,SA,TD'; NULL = all main types
    @CustomerID     NVARCHAR(100)  = NULL,       -- '' or NULL = all
    @ProductID      NVARCHAR(100)  = NULL,       -- '' or NULL = all
    @SsrsUserName   NVARCHAR(128)  = NULL        -- =User!UserID

AS
BEGIN
    SET NOCOUNT ON;

    IF @Report IS NULL OR @Report NOT IN ('DEPOSITS_CLIENTS', 'DEPOSITS_FI', 'DEBITOR_CLIENTS', 'DEBITOR_FI',
                                          'WALKIN', 'NEW_DEPOSITS', 'NON_RESIDENT', 'TOP50','TOP50_ALL')
        THROW 60050, 'rep.usp_rpt_deposits: unknown @Report value.', 1;

    DECLARE @write_log BIT = CASE WHEN @Report IN ('DEPOSITS_FI', 'DEBITOR_FI') THEN 0 ELSE 1 END;

    EXEC sec.usp_begin_report_session @report_code    = 'RPT_DEPOSITS',
                                      @ssrs_user_name = @SsrsUserName,
                                      @write_log      = @write_log;

    /*==========================================================================
      INVENTORY QUERY: DEPOSITS_CLIENTS, DEPOSITS_FI, DEBITOR_CLIENTS, DEBITOR_FI, WALKIN
    ==========================================================================*/
    IF @Report IN ('DEPOSITS_CLIENTS', 'DEPOSITS_FI', 'DEBITOR_CLIENTS', 'DEBITOR_FI', 'WALKIN')
    BEGIN
        SELECT
            a.rptdate,
            a.branchid,
            a.branch_name,
            a.prodid,
            a.ProdIdDelta,
            CASE WHEN a.CcyACode = 'LEK' THEN 'ALL' ELSE a.CcyACode END AS CcyACode,
            a.GlClassDescription,
            a.glclass,
            a.maintype,
            a.accountclass,
            a.accountclassdesc,
            a.Product_Code_Full AS OTP_Product_Code_Name,
            a.depositbalance AS Deposit_balance,
            a.depositbalanceall AS Deposit_balance_ALL,
            a.accruedinterest,
            a.accruedinterestall,
            a.interestrate,
            a.opendate,
            a.renewaldate,
            CASE WHEN a.prodid = '902022407004866835' THEN '2024-08-04' ELSE a.maturitydate END AS maturitydate,
            a.Autorollover,                                  
            CASE WHEN a.accountclass = '407195' THEN '18M' ELSE a.tenor END AS tenor,
            a.customrid,
            a.customername,
            a.OBA_MAINCLIENT_TYPE_CODE,
            a.OBA_MAINCLIENT_TYPE,
            a.OBA_SUBCLIENT_TYPE_CODE,
            a.OBA_SUBCLIENT_TYPE,
            a.OBA_DETALIEDCLIENT_TYPE_CODE,
            a.OBA_DETALIEDCLIENT_TYPE,
            a.crmcodeclient,
            CASE WHEN a.fi = 'Y' THEN 'Yes' ELSE 'No' END AS fi,
            a.FCode,
            a.country AS CountryOfRes,
            a.CrmFullName,
            CASE
                WHEN a.typ = 'debitor' AND a.WalkInd = 'N' THEN 'Debitors'
                WHEN a.WalkInd = 'Y' THEN 'Walkin'
                ELSE 'Deposit'
            END AS IndicatorDep
        FROM rpt.vw_fact_daily_deposits_Secured a
        WHERE a.rptdate = @RptDate
          AND (   (@Report = 'DEPOSITS_CLIENTS' AND a.fi = 'N' AND a.typ = 'deposit' AND a.WalkInd = 'N')
               OR (@Report = 'DEPOSITS_FI'      AND a.fi = 'Y' AND a.typ = 'deposit' AND a.WalkInd = 'N')
               OR (@Report = 'DEBITOR_CLIENTS'  AND a.fi = 'N' AND a.typ = 'debitor' AND a.WalkInd = 'N')
               OR (@Report = 'DEBITOR_FI'       AND a.fi = 'Y' AND a.typ = 'debitor' AND a.WalkInd = 'N')
               OR (@Report = 'WALKIN'           AND a.WalkInd = 'Y'))
          AND (@MainType IS NULL OR a.MainType IN (SELECT LTRIM(RTRIM(s.value)) FROM STRING_SPLIT(@MainType, ',') AS s))
          AND (@CustomerID IS NULL OR @CustomerID = '' OR a.CustomrId = @CustomerID)
          AND (@ProductID  IS NULL OR @ProductID  = '' OR a.ProdId   = @ProductID)
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*==========================================================================
      NEW_DEPOSITS: accounts opened in the period, each on its last date in the period
      Change 2: the RDL took each account's last date over ALL history
      (WHERE rptdate = (SELECT MAX(rptdate) ... WHERE prodid = a.prodid)), so an
      account still open after a past @DateTo had its last date outside the period
      and was dropped. Now the last date is taken within the period, in one pass.
      When @DateTo is the latest loaded date the result is the same as before.
    ==========================================================================*/
    IF @Report = 'NEW_DEPOSITS'
    BEGIN

		DECLARE @MaxRptDate DATE;

		SELECT @MaxRptDate = MAX(RptDate)
		FROM FactDepositsDaily;

        SELECT
            a.rptdate AS Last_Reporting_Date,
            a.branchid,
            a.branch_name,
            a.prodid,
            a.ProdIdDelta,
            CASE WHEN a.last_rptdate < @MaxRptDate THEN 'Closed' ELSE 'Open' END AS Deposit_Status,
            a.CcyACode,
            a.GlClassDescription,
            a.glclass,
            a.maintype,
            a.accountclass,
            a.accountclassdesc,
            a.Product_Code_Full AS OTP_Product_Code_Name,
            a.depositbalance AS Deposit_balance,
            a.depositbalanceall AS Deposit_balance_ALL,
            CASE WHEN a.maintype = 'TD' THEN a.InvAmt ELSE NULL END AS InitialAmount,
            CASE WHEN a.maintype = 'TD' THEN a.InvAmtAll ELSE NULL END AS InitialAmountAll,
            a.accruedinterest,
            a.accruedinterestall,
            a.interestrate,
            a.opendate,
            a.renewaldate,
            CASE WHEN a.prodid = '902022407004866835' THEN '2024-08-04' ELSE a.maturitydate END AS maturitydate,
            a.Autorollover,                                   -- change 1
            CASE WHEN a.accountclass = '407195' THEN '18M' ELSE a.tenor END AS tenor,
            a.customrid,
            a.customername,
            a.OBA_MAINCLIENT_TYPE_CODE,
            a.OBA_MAINCLIENT_TYPE,
            a.OBA_SUBCLIENT_TYPE_CODE,
            a.OBA_SUBCLIENT_TYPE,
            a.OBA_DETALIEDCLIENT_TYPE_CODE,
            a.OBA_DETALIEDCLIENT_TYPE,
            a.crmcodeclient,
            a.FCode,
            a.typ AS Type
        FROM (
            SELECT d.*,
                   MAX(d.rptdate) OVER (PARTITION BY d.prodid) AS last_rptdate
            FROM   rpt.vw_fact_daily_deposits_Secured d
            WHERE  d.WalkInd = 'N'
              AND  d.RptDate  BETWEEN @DateFrom AND @MaxRptDate
              AND  d.opendate BETWEEN @DateFrom AND @DateTo
              AND (@MainType IS NULL OR d.MainType IN (SELECT LTRIM(RTRIM(s.value)) FROM STRING_SPLIT(@MainType, ',') AS s))
        ) a
        WHERE a.rptdate = a.last_rptdate
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*==========================================================================
      NON_RESIDENT: query from the RDL
    ==========================================================================*/
    IF @Report = 'NON_RESIDENT'
    BEGIN
        SELECT  a.rptdate                                                         AS Reporting_date
               ,a.branchid                                                        AS Branch_code
               ,a.branch_name                                                     AS Branch_name
               ,a.prodid                                                          AS Deposit_account
               ,CASE WHEN a.CcyACode = 'LEK' THEN 'ALL'  ELSE a.CcyACode END      AS Currency_code
               ,a.glclass                                                         AS GL_class
               ,a.GlClassDescription                                              AS GL_Class_Name
               ,a.maintype                                                        AS Product_main_type
               ,a.accountclass                                                    AS Product_type
               ,a.accountclassdesc                                                AS Product_desc
               ,(CASE WHEN a.typ = 'debitor' THEN 0 ELSE a.depositbalance END)    AS Deposit_balance
               ,(CASE WHEN a.typ = 'debitor' THEN 0 ELSE a.depositbalanceall END) AS Deposit_balance_ALL
               ,a.accruedinterest                                                 AS Accrued_interest
               ,a.accruedinterestall                                              AS Accrued_interest_ALL
               ,a.interestrate                                                    AS Interest_rate
               ,a.opendate                                                        AS Open_date
               ,a.renewaldate                                                     AS Renewal_date
               ,a.maturitydate                                                    AS Maturity_date
               ,CASE WHEN a.Autorollover = 'YES' THEN 'Yes' ELSE 'No' END         AS Autorollover   -- change 1
               ,a.tenor                                                           AS Tenor
               ,a.customrid                                                       AS Customer_ID
               ,a.customername                                                    AS Customer_name
               ,a.oba_mainclient_type
               ,a.OBA_SUBCLIENT_TYPE
               ,a.OBA_DETALIEDCLIENT_TYPE
               ,a.crmcodeclient                                                   AS CRM_customer_code
               ,a.CrmFullName                                                     AS crmname
               ,a.country                                                         AS Country_of_Residence
        FROM rpt.vw_fact_daily_deposits_Secured a
        WHERE a.WalkInd = 'N'
          AND a.rptdate = @RptDate
          AND a.CountryOfRes <> 'AL'
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*==========================================================================
      TOP50: query from the RDL
    ==========================================================================*/
    IF @Report = 'TOP50'
    BEGIN
        ;WITH Deposits AS
        (
            SELECT
                a.customrid AS CUSTOMER_ID,
                a.customername AS CUSTOMER_NAME,
                b.ccy_code AS MONEDHA,
                SUM(CASE WHEN a.MainType = 'CA' THEN a.depositbalance ELSE 0 END) AS TOTAL_CA_BALANCE,
                SUM(CASE WHEN a.MainType = 'SA' THEN a.depositbalance ELSE 0 END) AS TOTAL_SA_BALANCE,
                SUM(CASE WHEN a.MainType = 'TD' THEN a.depositbalance ELSE 0 END) AS TOTAL_TD_BALANCE,
                SUM(a.depositbalance) AS TOTAL,
				  SUM(CASE WHEN a.MainType = 'CA' THEN a.depositbalanceALL ELSE 0 END) AS TOTAL_CA_BALANCEALL,
                SUM(CASE WHEN a.MainType = 'SA' THEN a.depositbalanceALL ELSE 0 END) AS TOTAL_SA_BALANCEALL,
                SUM(CASE WHEN a.MainType = 'TD' THEN a.depositbalanceALL ELSE 0 END) AS TOTAL_TD_BALANCEALL,
                SUM(a.depositbalanceALL) AS TOTALALL



            FROM rpt.vw_fact_daily_deposits_Secured a
            JOIN [ref].[Currency] b
                ON b.ccy_digit_code = a.ccydigcode
            WHERE a.rptdate = @RptDate
              AND a.ccydigcode IN ('008', '978', '840')
              AND a.WalkInd = 'N'
              AND a.Typ = 'deposit'
            GROUP BY
                a.customrid,
                a.customername,
                b.ccy_code
        )
        SELECT *
        FROM
        (
            SELECT *,
                   ROW_NUMBER() OVER
                   (
                       PARTITION BY MONEDHA
                       ORDER BY TOTAL DESC
                   ) AS row_num
            FROM Deposits
        ) x
        WHERE row_num <= 50
        OPTION (RECOMPILE);
        RETURN;
    END;


	    /*==========================================================================
      TOP50_ALL: top 50 customers across all currencies, converted amounts
      (sheet 4 of the RDL)
    ==========================================================================*/
    IF @Report = 'TOP50_ALL'
    BEGIN
        ;WITH Deposits AS
        (
            SELECT
                a.customrid AS CUSTOMER_ID,
                a.customername AS CUSTOMER_NAME,
        
                SUM(CASE WHEN a.MainType = 'CA' THEN a.depositbalanceALL ELSE 0 END) AS TOTAL_CA_BALANCEALL,
                SUM(CASE WHEN a.MainType = 'SA' THEN a.depositbalanceALL ELSE 0 END) AS TOTAL_SA_BALANCEALL,
                SUM(CASE WHEN a.MainType = 'TD' THEN a.depositbalanceALL ELSE 0 END) AS TOTAL_TD_BALANCEALL,
                SUM(a.depositbalanceALL) AS TOTALALL
            FROM rpt.vw_fact_daily_deposits_Secured a
 
            WHERE a.rptdate = @RptDate
             
              AND a.WalkInd = 'N'
              AND a.Typ = 'deposit'
            GROUP BY
                a.customrid,
                a.customername
        )
        SELECT TOP (50)
            CUSTOMER_ID,
            CUSTOMER_NAME,
            TOTAL_CA_BALANCEALL,
            TOTAL_SA_BALANCEALL,
            TOTAL_TD_BALANCEALL,
            TOTALALL,
            ROW_NUMBER() OVER (ORDER BY TOTALALL DESC) AS row_num
        FROM Deposits
        ORDER BY TOTALALL DESC
        OPTION (RECOMPILE);
        RETURN;
    END;


END;

GO
--#END [rep].[usp_rpt_deposits_inventory]

--#BEGIN [rep].[usp_rpt_fact_daily_trx] | SQL_STORED_PROCEDURE | modified 2026-08-29 14:43:33 | chars 441 | sha256 DC9C283200118B6B61A0F28E284B7E336AF0377846893F77C48A1341965477C4
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


CREATE   PROCEDURE [rep].[usp_rpt_fact_daily_trx]
    @DateFrom       DATE,
    @DateTo         DATE,
    @SsrsUserName   NVARCHAR(128) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sec.usp_begin_report_session @report_code = 'RPT_CTT',
                                      @ssrs_user_name = @SsrsUserName;

    SELECT *
    FROM   [rpt].[vw_fact_daily_trx_secured]
    WHERE  [book_dt] >= @DateFrom
      AND  [book_dt] <= @DateTo;
END;


GO
--#END [rep].[usp_rpt_fact_daily_trx]

--#BEGIN [rep].[usp_rpt_io_trx_summary] | SQL_STORED_PROCEDURE | modified 2026-12-23 11:09:06 | chars 63561 | sha256 4A2750972DA157FF4788A34BB620BE6581CC6FF31CEC260BF92DFB8F342A45F4
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO



/* =====================================================================================
   rep.usp_rpt_io_trx_summary
   -------------------------------------------------------------------------------------
   Report procedure for the Incoming / Outgoing Transfer summary reports (Transactions,
   Managers and branches, Customers, Banks). Same design as rep.usp_rpt_trx_summary (Internal Transfer):
   reads rep.trx_summary_daily through rpt.vw_trx_summary_daily_Secured only (row-level security
   for RPT_CTT; staff / private banking: name masked).

   @direction
     BOTH  incoming and outgoing transfers (default)
     INC   incoming transfers only   ref.trx_type_rid: trx_type 'Transfer', trx_subtype_code INC
     OUT   outgoing transfers only   ref.trx_type_rid: trx_type 'Transfer', trx_subtype_code OUT

   Rows read (scope)
     - the transaction types above with client_activity = 1
     - the bank's customer only: the credit side of an incoming transfer, the debit side of an
       outgoing one (cust_role C / D); with BOTH each transfer is read on its own side
     - that customer's main client type as at the transaction is known and is not 103 (non-customer);
       a client type without a main type code is left out too (same NULL behaviour as Internal Transfer)
     - status @trx_status (default V)
   With BOTH, Transactions, Volume and Commission add incoming and outgoing together, and Customers
   counts a customer with transfers in both directions once (use the DIRECTION level to split them).

   Transaction type name (prompt LIST_TYPE_NAME, filter @trx_type_names, summary level DETAILED)
     the detailed type of ref.trx_type_rid, or its sub type when it has no detailed type.

   Measures: Transactions = entries, Volume = transaction amount ALL / EUR, Commission = commission ALL,
   Customers = distinct customer IDs (as rep.usp_rpt_trx_summary).
   Banks = distinct counterparty banks; only when BANK or BIC is one of the levels, otherwise 0.

   Counterparty bank (levels BANK and BIC)
     the bank on the other side of the transfer: rep.trx_summary_daily.cpty_bank_code = ref.bic_codes.bic_code.
     BANK  one line per bank name: the BIC codes of ref.bic_codes with the same bank_name are one bank.
           A code without a name in ref.bic_codes is a bank of its own, shown as "CODE (no bank name)".
     BIC   one line per code, label "code - bank name".
     A transfer without a code is "(not assigned)" and is not counted in Banks.

   @dataset
     SUMMARY               one row per summary line (first x second x third level), current and
                           comparison period side by side, distinct customers per line, per
                           first-level group, per second-level group and in total; distinct banks in total
     TREND                 one row per first-level group x month or quarter (@group2 = BANK adds the distinct banks)
     PERIOD                the resolved current and comparison dates
     DEFAULTS              default year / month / quarter / month key / dates (last loaded book date)
     LIST_PERIOD_MONTH     months with data, newest first (MonthKey yyyymm, MonthLabel "October 2026")
     LIST_TYPE_NAME        transaction type names of @direction with data in the period (all names when none has)
     LIST_MAINCLIENT_TYPE  main client types a line can show (not the non-customer type, no "Not assigned")
     LIST_YEAR, LIST_MONTH, LIST_QUARTER, LIST_TOP_N   as rep.usp_rpt_trx_summary

   @group1 / @group2 / @group3   summary levels ('NONE' = no level), the reports send "Summary by" as
     LEVEL1>LEVEL2[>LEVEL3]: DIRECTION (Incoming / Outgoing), SUBTYPE, DETAILED (transaction type name),
     CHANNEL, NETWORK (payment network: ref.trx_type_rid.prod_code_cbs, label "code - prod_desc_cbs"),
     INITIATED, CURRENCY, MAIN_CLIENT_TYPE, CLIENT_TYPE, CLIENT_SUBTYPE, PORTFOLIO, CRM,
     CRM_SECTOR, CRM_DEPARTMENT, INPUT_USER, INPUT_SECTOR, INPUT_DEPARTMENT, TRX_REGION, TRX_BRANCH,
     ACC_BRANCH, CUSTOMER, ACTIVITY_BAND, BANK, BIC. (No amount bands in this family.)

   @top_n   first level CUSTOMER or BANK: the N largest by volume (ALL) of the current period, the rest in one
            line "Other customers" / "Other banks".

   Period, comparison year, client view (TRX / END), masking, top N customers: as
   rep.usp_rpt_trx_summary. "As at the end of the period": a customer that is a non-customer (103)
   or has no main type on the last day keeps its client type and CRM / KAM as at the transaction.
   ===================================================================================== */
CREATE   PROCEDURE [rep].[usp_rpt_io_trx_summary]
    @dataset              varchar(30),
    @direction            varchar(10)    = 'BOTH',
    @period_type          varchar(10)    = 'YTD',
    @year                 int            = NULL,
    @month                int            = NULL,
    @quarter              int            = NULL,
    @month_key            int            = NULL,
    @date_from            date           = NULL,
    @date_to              date           = NULL,
    @compare              varchar(10)    = 'PY',
    @time_grain           varchar(10)    = 'MONTH',
    @group1               varchar(30)    = 'DIRECTION',
    @group2               varchar(30)    = 'NONE',
    @group3               varchar(30)    = 'NONE',
    @trx_type_names       nvarchar(max)  = NULL,
    @main_client_types    nvarchar(4000) = NULL,
    @portfolio_types      nvarchar(4000) = NULL,
    @customer_id          nvarchar(50)   = NULL,
    @customer_name        nvarchar(200)  = NULL,
    @client_view          varchar(10)    = 'TRX',
    @trx_status           nvarchar(20)   = N'V',
    @top_n                int            = 0,
    @ssrs_user_name       nvarchar(256)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    /* ---- 1. Clean the parameters -------------------------------------------------------- */
    SET @direction         = ISNULL(UPPER(NULLIF(LTRIM(RTRIM(@direction)), '')), 'BOTH');
    SET @customer_id       = NULLIF(LTRIM(RTRIM(@customer_id)), N'');
    SET @customer_name     = NULLIF(LTRIM(RTRIM(@customer_name)), N'');
    SET @trx_type_names    = NULLIF(@trx_type_names, N'');
    SET @main_client_types = NULLIF(@main_client_types, N'');
    SET @portfolio_types   = NULLIF(@portfolio_types, N'');
    SET @compare           = ISNULL(@compare, 'NONE');
    SET @group1            = ISNULL(@group1, 'NONE');
    SET @group2            = ISNULL(@group2, 'NONE');
    SET @group3            = ISNULL(@group3, 'NONE');
    SET @client_view       = ISNULL(@client_view, 'TRX');
    IF @client_view = 'TODAY' SET @client_view = 'END';     -- earlier name of the same option
    IF @client_view <> 'END' SET @client_view = 'TRX';
    SET @top_n             = ISNULL(@top_n, 0);
    IF @direction NOT IN ('INC', 'OUT', 'BOTH')
        THROW 60080, 'rep.usp_rpt_io_trx_summary: @direction must be INC (incoming), OUT (outgoing) or BOTH.', 1;

    -- The family: ref.trx_type_rid rows of trx_type 'Transfer' with sub type code INC (incoming) or OUT (outgoing).
    -- The bank's customer is the credit side of an incoming transfer and the debit side of an outgoing one.
    DECLARE @rid_trx_type nvarchar(200) = N'Transfer',
            @one_role     char(1)       = CASE @direction WHEN 'INC' THEN 'C' WHEN 'OUT' THEN 'D' END;   -- NULL = both
    IF @month_key / 100 BETWEEN 1900 AND 2999 AND @month_key % 100 BETWEEN 1 AND 12   -- one "month" prompt (yyyymm)
        SELECT @year = @month_key / 100, @month = @month_key % 100, @quarter = (@month_key % 100 - 1) / 3 + 1;
    -- A list with every value the prompt offers (the prompts send all values when nothing is excluded) is the
    -- same as no filter: less work, same figures. The prompt offers the main types of ref.DimMappClient that
    -- have a name, except the non-customer type (103) the scope leaves out. A line whose client type has a main
    -- type code but no name shows "Not assigned"; with every offered type selected it still counts.
    IF @main_client_types IS NOT NULL
       AND NOT EXISTS (SELECT d.OBA_MAINCLIENT_TYPE FROM ref.DimMappClient AS d
                       WHERE ISNULL(d.OBA_MAINCLIENT_TYPE_CODE, '') <> '103' AND d.OBA_MAINCLIENT_TYPE IS NOT NULL
                       EXCEPT
                       SELECT x.value FROM STRING_SPLIT(@main_client_types, N'|') AS x)
        SET @main_client_types = NULL;
    IF @portfolio_types IS NOT NULL
       AND NOT EXISTS (SELECT p.v FROM (VALUES (N'BCRM'), (N'BKAM'), (N'OTHER')) AS p (v)
                       EXCEPT
                       SELECT x.value FROM STRING_SPLIT(@portfolio_types, N'|') AS x)
        SET @portfolio_types = NULL;

    /* ---- 2. Period ------------------------------------------------------------------------ */
    DECLARE @data_to   date = (SELECT MAX(book_dt) FROM rep.trx_summary_daily);
    DECLARE @yesterday date = DATEADD(DAY, -1, CAST(GETDATE() AS date));
    DECLARE @ref_dt    date = CASE WHEN @data_to IS NULL OR @data_to > @yesterday THEN @yesterday ELSE @data_to END;   -- last loaded book date, D-1 at most

    IF @dataset = 'DEFAULTS'
    BEGIN
        SELECT DefYear     = YEAR(@ref_dt),
               DefMonth    = MONTH(@ref_dt),
               DefQuarter  = DATEPART(QUARTER, @ref_dt),
               DefMonthKey = YEAR(@ref_dt) * 100 + MONTH(@ref_dt),
               DefFrom    = CAST(DATEFROMPARTS(YEAR(@ref_dt), 1, 1) AS datetime),
               DefTo      = CAST(@ref_dt AS datetime);
        RETURN;
    END;

    SET @year    = ISNULL(@year, YEAR(@ref_dt));
    SET @month   = ISNULL(@month, MONTH(@ref_dt));
    SET @quarter = ISNULL(@quarter, DATEPART(QUARTER, @ref_dt));

    DECLARE @cur_from date, @cur_to date;
    IF @period_type = 'MONTH'
        SELECT @cur_from = DATEFROMPARTS(@year, @month, 1),
               @cur_to   = EOMONTH(DATEFROMPARTS(@year, @month, 1));
    ELSE IF @period_type = 'QUARTER'
        SELECT @cur_from = DATEFROMPARTS(@year, (@quarter - 1) * 3 + 1, 1),
               @cur_to   = EOMONTH(DATEFROMPARTS(@year, @quarter * 3, 1));
    ELSE IF @period_type = 'YEAR'
        SELECT @cur_from = DATEFROMPARTS(@year, 1, 1),
               @cur_to   = DATEFROMPARTS(@year, 12, 31);
    ELSE IF @period_type = 'R12'
        SELECT @cur_from = DATEADD(MONTH, -11, DATEFROMPARTS(@year, @month, 1)),
               @cur_to   = EOMONTH(DATEFROMPARTS(@year, @month, 1));
    ELSE IF @period_type = 'CUSTOM'
        SELECT @cur_from = ISNULL(@date_from, DATEFROMPARTS(YEAR(@ref_dt), MONTH(@ref_dt), 1)),
               @cur_to   = ISNULL(@date_to, @ref_dt);
    ELSE   -- YTD, "Year to selected date": January to the selected month (the current month: to D-1)
        SELECT @cur_from = DATEFROMPARTS(@year, 1, 1),
               @cur_to   = EOMONTH(DATEFROMPARTS(@year, @month, 1));

    IF @cur_to > @ref_dt SET @cur_to = @ref_dt;   -- stop at the last loaded book date, D-1 at most (like for like)

    DECLARE @cmp_from date = CASE WHEN @compare = 'PY' THEN DATEADD(YEAR, -1, @cur_from) END,
            @cmp_to   date = CASE WHEN @compare = 'PY' THEN DATEADD(YEAR, -1, @cur_to)   END;

    IF @dataset = 'PERIOD'
    BEGIN
        SELECT CurFrom = CAST(@cur_from AS datetime),
               CurTo   = CAST(@cur_to   AS datetime),
               CmpFrom = CAST(@cmp_from AS datetime),
               CmpTo   = CAST(@cmp_to   AS datetime),
               DataTo  = CAST(@data_to  AS datetime);
        RETURN;
    END;

    /* ---- 3. Prompt lists ------------------------------------------------------------------ */
    IF @dataset = 'LIST_TOP_N'      -- "Top customers" / "Top banks": a choice only when the summary starts with them
    BEGIN
        SELECT TopN = v.TopN,
               TopNLabel = CASE WHEN v.TopN <= 0 AND 'BANK' IN (@group1, @group2, @group3) THEN N'All banks' ELSE v.TopNLabel END
        FROM (VALUES (10, N'Top 10', 1), (20, N'Top 20', 2), (50, N'Top 50', 3), (100, N'Top 100', 4),
                     (-1, N'All customers', 5),       -- Top customers: every customer
                     (0, N'All customers', 6)) AS v (TopN, TopNLabel, SortOrder)
        WHERE (@group1 IN ('CUSTOMER', 'BANK') AND v.TopN <> 0)                  -- Top 10 ... Top 100, then All
           OR (ISNULL(@group1, 'NONE') NOT IN ('CUSTOMER', 'BANK') AND v.TopN = 0)  -- other summaries: the prompt is not used
        ORDER BY v.SortOrder;
        RETURN;
    END;

    IF @dataset = 'LIST_YEAR'
    BEGIN
        DECLARE @min_y int = YEAR((SELECT MIN(book_dt) FROM rep.trx_summary_daily)),
                @max_y int = YEAR(@ref_dt);
        IF @min_y IS NULL OR @min_y > @max_y SET @min_y = @max_y;
        WITH y AS (SELECT YearId = @min_y UNION ALL SELECT YearId + 1 FROM y WHERE YearId < @max_y)
        SELECT YearId FROM y ORDER BY YearId DESC
        OPTION (MAXRECURSION 200);
        RETURN;
    END;

    IF @dataset = 'LIST_MONTH'
    BEGIN
        SELECT MonthId = CAST(MonthId AS int), MonthName = MAX(MonthName)
        FROM ref.date
        GROUP BY MonthId
        ORDER BY MonthId;
        RETURN;
    END;

    IF @dataset = 'LIST_QUARTER'
    BEGIN
        SELECT QuarterId = CAST(QuarterId AS int), QuarterName = MAX(QuarterName)
        FROM ref.date
        GROUP BY QuarterId
        ORDER BY QuarterId;
        RETURN;
    END;

    IF @dataset = 'LIST_PERIOD_MONTH'      -- months with data, newest first: 202610 / October 2026
    BEGIN
        DECLARE @first_m date = ISNULL((SELECT MIN(book_dt) FROM rep.trx_summary_daily), @ref_dt);
        SET @first_m = DATEFROMPARTS(YEAR(@first_m), MONTH(@first_m), 1);
        WITH m AS
        (
            SELECT first_day = @first_m
            UNION ALL
            SELECT DATEADD(MONTH, 1, first_day) FROM m WHERE first_day < DATEFROMPARTS(YEAR(@ref_dt), MONTH(@ref_dt), 1)
        )
        SELECT MonthKey   = YEAR(m.first_day) * 100 + MONTH(m.first_day),
               MonthLabel = ISNULL(MAX(d.MonthName), DATENAME(MONTH, m.first_day)) + N' ' + CAST(YEAR(m.first_day) AS nvarchar(4))
        FROM m
        LEFT JOIN ref.date AS d ON d.DateId = m.first_day
        GROUP BY m.first_day
        ORDER BY MonthKey DESC
        OPTION (MAXRECURSION 1200);
        RETURN;
    END;

    IF @dataset = 'LIST_MAINCLIENT_TYPE'   -- the bank's customers only: no non-customer type (103), no "Not assigned"
    BEGIN
        SELECT DISTINCT Main_Client_Type = d.OBA_MAINCLIENT_TYPE
        FROM ref.DimMappClient AS d
        WHERE ISNULL(d.OBA_MAINCLIENT_TYPE_CODE, '') <> '103'
          AND d.OBA_MAINCLIENT_TYPE IS NOT NULL
        ORDER BY Main_Client_Type;
        RETURN;
    END;

    IF @dataset NOT IN ('LIST_TYPE_NAME', 'SUMMARY', 'TREND')
    BEGIN
        RAISERROR('rep.usp_rpt_io_trx_summary: unknown @dataset %s', 16, 1, @dataset);
        RETURN;
    END;

    IF @dataset = 'TREND' AND ISNULL(@time_grain, 'NONE') NOT IN ('MONTH', 'QUARTER')
    BEGIN   -- no trend asked: same columns, no rows, no work
        SELECT G1Key = CAST(NULL AS nvarchar(400)), G1Label = CAST(NULL AS nvarchar(400)), SortKey1 = CAST(NULL AS int),
               BucketKey = CAST(NULL AS int), BucketLabel = CAST(NULL AS nvarchar(50)),
               Trx_C = CAST(NULL AS int), Trx_P = CAST(NULL AS int),
               VolALL_C = CAST(NULL AS decimal(19,2)), VolALL_P = CAST(NULL AS decimal(19,2)),
               VolEUR_C = CAST(NULL AS decimal(19,2)), VolEUR_P = CAST(NULL AS decimal(19,2)),
               Comm_C = CAST(NULL AS decimal(19,2)), Comm_P = CAST(NULL AS decimal(19,2)),
               Cust_C = CAST(NULL AS int), Cust_P = CAST(NULL AS int),
               BCust_C = CAST(NULL AS int), BCust_P = CAST(NULL AS int),
               G1Cust_C = CAST(NULL AS int), G1Cust_P = CAST(NULL AS int),
               TCust_C = CAST(NULL AS int), TCust_P = CAST(NULL AS int),
               Bank_C = CAST(NULL AS int), Bank_P = CAST(NULL AS int),
               TBank_C = CAST(NULL AS int), TBank_P = CAST(NULL AS int)
        WHERE 1 = 0;
        RETURN;
    END;

    /* ---- 4. Transaction types in scope ----------------------------------------------------- */
    -- One row per ref.trx_type_rid id of the direction(s) chosen, with client activity, and the side the bank's
    -- customer is on; the big queries join this small table instead of filtering ref.trx_type_rid row by row.
    SELECT r.id,
           cust_role     = CAST(CASE r.trx_subtype_code WHEN 'INC' THEN 'C' ELSE 'D' END AS char(1)),
           direction     = CAST(CASE r.trx_subtype_code WHEN 'INC' THEN N'Incoming' ELSE N'Outgoing' END AS nvarchar(20)),
           trx_type_name = ISNULL(r.trx_detailed_type, r.trx_subtype),     -- "Transaction type name"
           r.trx_subtype,
           r.channel,
           network_code  = CAST(r.prod_code_cbs AS nvarchar(50)),         -- payment network (CBS product code)
           network_name  = CAST(r.prod_desc_cbs AS nvarchar(200)),
           r.client_initiated
    INTO #rid
    FROM ref.trx_type_rid AS r
    WHERE r.trx_type = @rid_trx_type
      AND r.trx_subtype_code IN ('INC', 'OUT')
      AND (@direction = 'BOTH' OR r.trx_subtype_code = @direction)
      AND r.client_activity = 1;

    CREATE CLUSTERED INDEX cx_rid ON #rid (id);

    IF @dataset = 'LIST_TYPE_NAME'         -- names with data in the current or comparison period
    BEGIN
        CREATE TABLE #tn (Transaction_Type_Name nvarchar(200) NOT NULL);

        INSERT INTO #tn (Transaction_Type_Name)
        SELECT DISTINCT LEFT(r.trx_type_name, 200)
        FROM #rid AS r
        WHERE r.trx_type_name IS NOT NULL
          AND EXISTS (SELECT 1
                      FROM rep.trx_summary_daily AS s
                      WHERE s.trx_type_id = r.id
                        AND (s.book_dt BETWEEN @cur_from AND @cur_to OR s.book_dt BETWEEN @cmp_from AND @cmp_to));

        IF NOT EXISTS (SELECT 1 FROM #tn)              -- no data in the period: offer every name in scope
            INSERT INTO #tn (Transaction_Type_Name)
            SELECT DISTINCT LEFT(r.trx_type_name, 200) FROM #rid AS r WHERE r.trx_type_name IS NOT NULL;

        SELECT Transaction_Type_Name FROM #tn ORDER BY Transaction_Type_Name;
        RETURN;
    END;

    IF @trx_type_names IS NOT NULL         -- the names chosen in the prompt
        DELETE FROM #rid
        WHERE trx_type_name IS NULL
           OR trx_type_name NOT IN (SELECT x.value FROM STRING_SPLIT(@trx_type_names, N'|') AS x);

    /* ---- 5. Viewer identity for the row-level security (one audit row per report run) ----- */
    DECLARE @write_log bit = CASE WHEN @dataset = 'SUMMARY' THEN 1 ELSE 0 END;

    EXEC sec.usp_begin_report_session @report_code    = 'RPT_CTT',
                                      @ssrs_user_name = @ssrs_user_name,
                                      @write_log      = @write_log;

    /* ---- 6. Lookups ----------------------------------------------------------------------- */
    -- Client types, one row per id
    SELECT id                       = d.id,
           OBA_MAINCLIENT_TYPE      = MAX(d.OBA_MAINCLIENT_TYPE),
           OBA_MAINCLIENT_TYPE_CODE = MAX(d.OBA_MAINCLIENT_TYPE_CODE),
           OBA_CLIENT_TYPE          = MAX(d.OBA_CLIENT_TYPE),
           OBA_SUBCLIENT_TYPE       = MAX(d.OBA_SUBCLIENT_TYPE),
           OBA_SUBCLIENT_TYPE_CODE  = MAX(d.OBA_SUBCLIENT_TYPE_CODE)
    INTO #dmc
    FROM ref.DimMappClient AS d
    GROUP BY d.id;

    -- Branch and region names (latest version of each branch)
    SELECT branch_code = CAST(x.branch_code AS nvarchar(50)), branch_name = LEFT(x.branch_name, 200)
    INTO #br
    FROM (SELECT branch_code, branch_name,
                 rn = ROW_NUMBER() OVER (PARTITION BY branch_code ORDER BY effective_to DESC)
          FROM ref.branches) AS x
    WHERE x.rn = 1;

    SELECT region_code = CAST(region_code AS nvarchar(50)), region_name = LEFT(MAX(region_name), 200)
    INTO #rg
    FROM ref.branches
    WHERE region_code IS NOT NULL
    GROUP BY region_code;

    DECLARE @need_ccy        bit = IIF('CURRENCY'         IN (@group1, @group2, @group3), 1, 0),
            @need_inp        bit = IIF('INPUT_USER'       IN (@group1, @group2, @group3), 1, 0),
            @need_inp_sector bit = IIF('INPUT_SECTOR'     IN (@group1, @group2, @group3), 1, 0),
            @need_inp_dept   bit = IIF('INPUT_DEPARTMENT' IN (@group1, @group2, @group3), 1, 0),
            @need_region     bit = IIF('TRX_REGION'       IN (@group1, @group2, @group3), 1, 0),
            @need_tbranch    bit = IIF('TRX_BRANCH'       IN (@group1, @group2, @group3), 1, 0),
            @need_abranch    bit = IIF('ACC_BRANCH'       IN (@group1, @group2, @group3), 1, 0),
            @need_bank       bit = IIF('BANK' IN (@group1, @group2, @group3) OR 'BIC' IN (@group1, @group2, @group3), 1, 0),
            -- a level that shows client type, portfolio or CRM / KAM (as at the transaction or the end of the period)
            @need_client     bit = IIF(@group1 IN ('MAIN_CLIENT_TYPE', 'CLIENT_TYPE', 'CLIENT_SUBTYPE', 'PORTFOLIO', 'CRM', 'CRM_SECTOR', 'CRM_DEPARTMENT')
                                    OR @group2 IN ('MAIN_CLIENT_TYPE', 'CLIENT_TYPE', 'CLIENT_SUBTYPE', 'PORTFOLIO', 'CRM', 'CRM_SECTOR', 'CRM_DEPARTMENT')
                                    OR @group3 IN ('MAIN_CLIENT_TYPE', 'CLIENT_TYPE', 'CLIENT_SUBTYPE', 'PORTFOLIO', 'CRM', 'CRM_SECTOR', 'CRM_DEPARTMENT'), 1, 0);

    /* ---- 7. Rows of the current and comparison period (secured, in scope) ------------------ */
    CREATE TABLE #s
    (
        per                char(1)        NOT NULL,     -- C = current period, P = comparison period
        bucket_key         int            NOT NULL,     -- month (yyyymm) or quarter (yyyyq) on the current-period calendar
        customer_key       bigint         NULL,
        customer_id        nvarchar(50)   NULL,         -- real customer ID (not masked in the summaries)
        is_masked          bit            NOT NULL,     -- staff / private banking customer at this entry
        masked_name        nvarchar(50)   NULL,         -- STAFF / PRIVATE BANKING: shown instead of the name
        trx_type_id        varchar(50)    NULL,
        client_id_type     varchar(50)    NULL,         -- as at the transaction
        crm_user_code      nvarchar(50)   NULL,
        crm_user_name      nvarchar(400)  NULL,
        crm_portfolio_type nvarchar(100)  NULL,
        crm_sector         nvarchar(400)  NULL,
        crm_department     nvarchar(400)  NULL,
        acc_ccy            varchar(10)    NULL,
        input_user_id      nvarchar(50)   NULL,
        input_user_name    nvarchar(400)  NULL,
        input_sector       nvarchar(400)  NULL,
        input_department   nvarchar(400)  NULL,
        trx_region_code    nvarchar(50)   NULL,
        trx_branch_code    nvarchar(50)   NULL,
        acc_branch_code    nvarchar(50)   NULL,
        cpty_bank_code     nvarchar(50)   NULL,         -- counterparty bank (BIC), only for the levels BANK / BIC
        trx_cnt            int            NOT NULL,
        amount             decimal(19,2)  NULL,
        vol_all            decimal(19,2)  NULL,
        vol_eur            decimal(19,2)  NULL,
        commission_all     decimal(19,2)  NULL,
        max_eur            decimal(19,2)  NULL
    );

    INSERT INTO #s
    (
        per, bucket_key, customer_key, customer_id, is_masked, masked_name, trx_type_id, client_id_type,
        crm_user_code, crm_user_name, crm_portfolio_type, crm_sector, crm_department,
        acc_ccy, input_user_id, input_user_name, input_sector, input_department,
        trx_region_code, trx_branch_code, acc_branch_code, cpty_bank_code,
        trx_cnt, amount, vol_all, vol_eur, commission_all, max_eur
    )
    SELECT
        p.per, tk.bucket_key, s.customer_key, s.customer_id, s.is_masked, s.masked_name, s.trx_type_id, s.client_id_type,
        s.crm_user_code, s.crm_user_name, s.crm_portfolio_type, s.crm_sector, s.crm_department,
        g.acc_ccy, g.input_user_id, g.input_user_name, g.input_sector, g.input_department,
        g.trx_region_code, g.trx_branch_code, g.acc_branch_code, g.cpty_bank_code,
        trx_cnt        = SUM(s.trx_cnt),
        amount         = SUM(s.amount),
        vol_all        = SUM(s.trx_amount_all),
        vol_eur        = SUM(s.trx_amount_eur),
        commission_all = SUM(s.commission_all),
        max_eur        = MAX(s.max_trx_amount_eur)
    FROM rpt.vw_trx_summary_daily_Secured AS s
    JOIN #rid AS r ON r.id = s.trx_type_id                    -- direction(s), client activity, names chosen
                  AND r.cust_role = s.cust_role               -- on the bank's customer's side of each transfer
    -- the bank's customer's main type as at the transaction: known and not a non-customer (103)
    JOIN #dmc AS pm ON pm.id = s.client_id_type
                   AND pm.OBA_MAINCLIENT_TYPE_CODE <> '103'
    LEFT JOIN rep.dim_customer AS tn ON @customer_name IS NOT NULL AND tn.customer_key = s.customer_key
    CROSS APPLY (SELECT per = CASE WHEN s.book_dt BETWEEN @cur_from AND @cur_to THEN 'C' ELSE 'P' END) AS p
    CROSS APPLY (SELECT dt = IIF(p.per = 'P', DATEADD(YEAR, 1, s.book_dt), s.book_dt)) AS td
    CROSS APPLY (SELECT bucket_key = CASE WHEN @dataset <> 'TREND' THEN 0
                                          WHEN @time_grain = 'MONTH'   THEN YEAR(td.dt) * 100 + MONTH(td.dt)
                                          WHEN @time_grain = 'QUARTER' THEN YEAR(td.dt) * 10 + DATEPART(QUARTER, td.dt)
                                          ELSE 0 END) AS tk
    CROSS APPLY (SELECT acc_ccy          = IIF(@need_ccy = 1, s.acc_ccy, NULL),
                        input_user_id    = IIF(@need_inp = 1, s.input_user_id, NULL),
                        input_user_name  = IIF(@need_inp = 1, s.input_user_name, NULL),
                        input_sector     = IIF(@need_inp_sector = 1, s.input_sector, NULL),
                        input_department = IIF(@need_inp_dept = 1, s.input_department, NULL),
                        trx_region_code  = IIF(@need_region = 1, s.trx_region_code, NULL),
                        trx_branch_code  = IIF(@need_tbranch = 1, s.trx_branch_code, NULL),
                        acc_branch_code  = IIF(@need_abranch = 1, s.acc_branch_code, NULL),
                        cpty_bank_code   = IIF(@need_bank = 1, NULLIF(LTRIM(RTRIM(s.cpty_bank_code)), ''), NULL)) AS g
    WHERE (s.book_dt BETWEEN @cur_from AND @cur_to OR s.book_dt BETWEEN @cmp_from AND @cmp_to)
      AND (@one_role      IS NULL OR s.cust_role = @one_role) -- one direction: lets the optimizer use the side directly
      AND (@trx_status    IS NULL OR s.trx_status = @trx_status)
      AND (@customer_id   IS NULL OR LTRIM(RTRIM(s.customer_id)) = @customer_id)
      AND (@customer_name IS NULL OR IIF(s.is_masked = 1, s.masked_name, tn.customer_name) LIKE N'%' + @customer_name + N'%')
    GROUP BY
        p.per, tk.bucket_key, s.customer_key, s.customer_id, s.is_masked, s.masked_name, s.trx_type_id, s.client_id_type,
        s.crm_user_code, s.crm_user_name, s.crm_portfolio_type, s.crm_sector, s.crm_department,
        g.acc_ccy, g.input_user_id, g.input_user_name, g.input_sector, g.input_department,
        g.trx_region_code, g.trx_branch_code, g.acc_branch_code, g.cpty_bank_code
    OPTION (RECOMPILE);

    -- Bank names of the counterparty codes read: one row per code (ref.bic_codes may hold a code more than once),
    -- and one spelling per name, so that the codes of a bank are one line in the report as well.
    CREATE TABLE #bic (bic_code nvarchar(50) NOT NULL PRIMARY KEY, bank_name nvarchar(200) NULL);
    IF @need_bank = 1
        INSERT INTO #bic (bic_code, bank_name)
        SELECT x.bic_code, MIN(x.bank_name) OVER (PARTITION BY x.bank_name)
        FROM (SELECT bic_code  = c.cpty_bank_code,
                     bank_name = MAX(LEFT(NULLIF(LTRIM(RTRIM(b.bank_name)), ''), 200))
              FROM (SELECT DISTINCT cpty_bank_code FROM #s WHERE cpty_bank_code IS NOT NULL) AS c
              JOIN ref.bic_codes AS b ON b.bic_code = c.cpty_bank_code
              GROUP BY c.cpty_bank_code) AS x;

    /* ---- 8. Client type and CRM / KAM as at the end of the period (and customer names) ---- */
    CREATE TABLE #client_as_at
    (
        customer_key        bigint         NOT NULL PRIMARY KEY,
        customer_name       nvarchar(400)  NULL,
        client_id_type      varchar(50)    NULL,
        crm_code            nvarchar(50)   NULL,
        crm_name            nvarchar(400)  NULL,
        crm_portfolio       nvarchar(100)  NULL,
        crm_sector_code     nvarchar(100)  NULL,
        crm_sector          nvarchar(400)  NULL,
        crm_department_code nvarchar(100)  NULL,
        crm_department      nvarchar(400)  NULL
    );

    IF 'CUSTOMER' IN (@group1, @group2, @group3)
       OR (@client_view = 'END' AND (@need_client = 1 OR @main_client_types IS NOT NULL OR @portfolio_types IS NOT NULL))
    BEGIN
        INSERT INTO #client_as_at (customer_key)
        SELECT DISTINCT customer_key FROM #s WHERE customer_key IS NOT NULL;

        EXEC rep.usp_client_as_at @as_at = @cur_to;
    END;

    /* ---- 9. Summary lines per period ------------------------------------------------------ */
    CREATE TABLE #b
    (
        per                char(1)        NOT NULL,
        bucket_key         int            NULL,
        customer_id        nvarchar(50)   NULL,
        customer_name      nvarchar(400)  NULL,
        d_subtype          nvarchar(200)  NULL,
        d_detailed         nvarchar(200)  NULL,
        d_channel          nvarchar(100)  NULL,
        d_network          nvarchar(50)   NULL,
        d_network_name     nvarchar(200)  NULL,
        d_initiated        nvarchar(50)   NULL,
        d_ccy              nvarchar(10)   NULL,
        d_direction        nvarchar(20)   NULL,
        d_main_type        nvarchar(200)  NULL,
        d_client_type      nvarchar(200)  NULL,
        d_client_sub       nvarchar(200)  NULL,
        d_portfolio        nvarchar(20)   NULL,
        d_crm_code         nvarchar(50)   NULL,
        d_crm_name         nvarchar(200)  NULL,
        d_crm_sector       nvarchar(200)  NULL,
        d_crm_dept         nvarchar(200)  NULL,
        d_inp_user         nvarchar(50)   NULL,
        d_inp_name         nvarchar(200)  NULL,
        d_inp_sector       nvarchar(200)  NULL,
        d_inp_dept         nvarchar(200)  NULL,
        d_trx_region       nvarchar(50)   NULL,
        d_trx_region_name  nvarchar(200)  NULL,
        d_trx_branch       nvarchar(50)   NULL,
        d_trx_branch_name  nvarchar(200)  NULL,
        d_acc_branch       nvarchar(50)   NULL,
        d_acc_branch_name  nvarchar(200)  NULL,
        d_bank             nvarchar(200)  NULL,         -- bank name, or the code when it has no name
        d_bank_label       nvarchar(300)  NULL,
        d_bic              nvarchar(50)   NULL,
        d_bic_name         nvarchar(200)  NULL,
        d_activity         int            NULL,
        trx_cnt            int            NOT NULL,
        amount             decimal(19,2)  NULL,
        amount_all         decimal(19,2)  NULL,
        amount_eur         decimal(19,2)  NULL,
        commission_all     decimal(19,2)  NULL,
        max_amount_eur     decimal(19,2)  NULL
    );

    INSERT INTO #b
    (
        per, bucket_key, customer_id, customer_name,
        d_subtype, d_detailed, d_channel, d_network, d_network_name, d_initiated, d_ccy, d_direction,
        d_main_type, d_client_type, d_client_sub, d_portfolio,
        d_crm_code, d_crm_name, d_crm_sector, d_crm_dept,
        d_inp_user, d_inp_name, d_inp_sector, d_inp_dept,
        d_trx_region, d_trx_region_name, d_trx_branch, d_trx_branch_name, d_acc_branch, d_acc_branch_name,
        d_bank, d_bank_label, d_bic, d_bic_name,
        d_activity,
        trx_cnt, amount, amount_all, amount_eur, commission_all, max_amount_eur
    )
    SELECT
        s.per, s.bucket_key, s.customer_id, nm.customer_name,
        d.d_subtype, d.d_detailed, d.d_channel, d.d_network, d.d_network_name, d.d_initiated, d.d_ccy, d.d_direction,
        d.d_main_type, d.d_client_type, d.d_client_sub, d.d_portfolio,
        d.d_crm_code, d.d_crm_name, d.d_crm_sector, d.d_crm_dept,
        d.d_inp_user, d.d_inp_name, d.d_inp_sector, d.d_inp_dept,
        d.d_trx_region, d.d_trx_region_name, d.d_trx_branch, d.d_trx_branch_name, d.d_acc_branch, d.d_acc_branch_name,
        d.d_bank, d.d_bank_label, d.d_bic, d.d_bic_name,
        d_activity     = NULL,
        trx_cnt        = SUM(s.trx_cnt),
        amount         = SUM(s.amount),
        amount_all     = SUM(s.vol_all),
        amount_eur     = SUM(s.vol_eur),
        commission_all = SUM(s.commission_all),
        max_amount_eur = MAX(s.max_eur)
    FROM #s AS s
    JOIN #rid                   AS r  ON r.id = s.trx_type_id
    LEFT JOIN #client_as_at     AS cc ON cc.customer_key = s.customer_key
    LEFT JOIN #dmc              AS e  ON e.id = cc.client_id_type          -- client type on the last day of the period
    -- "As at the end of the period": the customer takes its end-of-period client type and CRM / KAM only if it is
    -- still a customer then (a main type, not 103 = non-customer); otherwise it keeps its position at the
    -- transaction - the one that passed the scope rule (main type known, not 103).
    CROSS APPLY (SELECT use_end = CASE WHEN @client_view <> 'END' THEN 0
                                       WHEN ISNULL(e.OBA_MAINCLIENT_TYPE_CODE, '103') <> '103'
                                            AND e.OBA_MAINCLIENT_TYPE IS NOT NULL THEN 1
                                       ELSE 0 END) AS ue
    LEFT JOIN #dmc              AS m  ON m.id = IIF(ue.use_end = 1, cc.client_id_type, s.client_id_type)
    LEFT JOIN #br               AS tb ON tb.branch_code = s.trx_branch_code
    LEFT JOIN #br               AS ab ON ab.branch_code = s.acc_branch_code
    LEFT JOIN #rg               AS rg ON rg.region_code = s.trx_region_code
    LEFT JOIN #bic              AS bk ON bk.bic_code = s.cpty_bank_code
    CROSS APPLY (SELECT customer_name = IIF(s.is_masked = 1, s.masked_name, cc.customer_name)) AS nm
    CROSS APPLY (SELECT main_type  = ISNULL(m.OBA_MAINCLIENT_TYPE, N'Not assigned'),
                        portfolio  = CASE WHEN IIF(ue.use_end = 1, cc.crm_portfolio, s.crm_portfolio_type) IN (N'BCRM', N'BKAM')
                                          THEN IIF(ue.use_end = 1, cc.crm_portfolio, s.crm_portfolio_type) ELSE N'OTHER' END,
                        crm_code   = IIF(ue.use_end = 1, cc.crm_code,       s.crm_user_code),
                        crm_name   = IIF(ue.use_end = 1, cc.crm_name,       s.crm_user_name),
                        crm_sector = IIF(ue.use_end = 1, cc.crm_sector,     s.crm_sector),
                        crm_dept   = IIF(ue.use_end = 1, cc.crm_department, s.crm_department)) AS v
    CROSS APPLY (SELECT
        d_subtype         = CASE WHEN 'SUBTYPE'          IN (@group1, @group2, @group3) THEN LEFT(r.trx_subtype, 200) END,
        d_detailed        = CASE WHEN 'DETAILED'         IN (@group1, @group2, @group3) THEN LEFT(r.trx_type_name, 200) END,
        d_channel         = CASE WHEN 'CHANNEL'          IN (@group1, @group2, @group3) THEN LEFT(r.channel, 100) END,
        d_network         = CASE WHEN 'NETWORK'          IN (@group1, @group2, @group3) THEN LEFT(r.network_code, 50) END,
        d_network_name    = CASE WHEN 'NETWORK'          IN (@group1, @group2, @group3) THEN LEFT(r.network_name, 200) END,
        d_initiated       = CASE WHEN 'INITIATED'        IN (@group1, @group2, @group3)
                                 THEN CASE WHEN r.client_initiated = 1 THEN N'Customer' ELSE N'Bank / automatic' END END,
        d_ccy             = CASE WHEN 'CURRENCY'         IN (@group1, @group2, @group3) THEN s.acc_ccy END,
        d_direction       = CASE WHEN 'DIRECTION'        IN (@group1, @group2, @group3) THEN r.direction END,
        d_main_type       = CASE WHEN 'MAIN_CLIENT_TYPE' IN (@group1, @group2, @group3) THEN LEFT(v.main_type, 200) END,
        d_client_type     = CASE WHEN 'CLIENT_TYPE'      IN (@group1, @group2, @group3) THEN LEFT(m.OBA_CLIENT_TYPE, 200) END,
        d_client_sub      = CASE WHEN 'CLIENT_SUBTYPE'   IN (@group1, @group2, @group3) THEN LEFT(m.OBA_SUBCLIENT_TYPE, 200) END,
        d_portfolio       = CASE WHEN 'PORTFOLIO'        IN (@group1, @group2, @group3) THEN v.portfolio END,
        d_crm_code        = CASE WHEN 'CRM'              IN (@group1, @group2, @group3) THEN v.crm_code END,
        d_crm_name        = CASE WHEN 'CRM'              IN (@group1, @group2, @group3) THEN LEFT(v.crm_name, 200) END,
        d_crm_sector      = CASE WHEN 'CRM_SECTOR'       IN (@group1, @group2, @group3) THEN LEFT(v.crm_sector, 200) END,
        d_crm_dept        = CASE WHEN 'CRM_DEPARTMENT'   IN (@group1, @group2, @group3) THEN LEFT(v.crm_dept, 200) END,
        d_inp_user        = CASE WHEN 'INPUT_USER'       IN (@group1, @group2, @group3) THEN s.input_user_id END,
        d_inp_name        = CASE WHEN 'INPUT_USER'       IN (@group1, @group2, @group3) THEN LEFT(s.input_user_name, 200) END,
        d_inp_sector      = CASE WHEN 'INPUT_SECTOR'     IN (@group1, @group2, @group3) THEN LEFT(s.input_sector, 200) END,
        d_inp_dept        = CASE WHEN 'INPUT_DEPARTMENT' IN (@group1, @group2, @group3) THEN LEFT(s.input_department, 200) END,
        d_trx_region      = CASE WHEN 'TRX_REGION'       IN (@group1, @group2, @group3) THEN s.trx_region_code END,
        d_trx_region_name = CASE WHEN 'TRX_REGION'       IN (@group1, @group2, @group3) THEN LEFT(rg.region_name, 200) END,
        d_trx_branch      = CASE WHEN 'TRX_BRANCH'       IN (@group1, @group2, @group3) THEN s.trx_branch_code END,
        d_trx_branch_name = CASE WHEN 'TRX_BRANCH'       IN (@group1, @group2, @group3) THEN LEFT(tb.branch_name, 200) END,
        d_acc_branch      = CASE WHEN 'ACC_BRANCH'       IN (@group1, @group2, @group3) THEN s.acc_branch_code END,
        d_acc_branch_name = CASE WHEN 'ACC_BRANCH'       IN (@group1, @group2, @group3) THEN LEFT(ab.branch_name, 200) END,
        d_bank            = IIF(@need_bank = 1, ISNULL(bk.bank_name, s.cpty_bank_code), NULL),
        d_bank_label      = IIF(@need_bank = 1, ISNULL(bk.bank_name, s.cpty_bank_code + N' (no bank name)'), NULL),
        d_bic             = CASE WHEN 'BIC'              IN (@group1, @group2, @group3) THEN s.cpty_bank_code END,
        d_bic_name        = CASE WHEN 'BIC'              IN (@group1, @group2, @group3) THEN bk.bank_name END
    ) AS d
    WHERE (@main_client_types IS NULL OR v.main_type IN (SELECT value FROM STRING_SPLIT(@main_client_types, N'|')))
      AND (@portfolio_types   IS NULL OR v.portfolio IN (SELECT value FROM STRING_SPLIT(@portfolio_types, N'|')))
    GROUP BY
        s.per, s.bucket_key, s.customer_id, nm.customer_name,
        d.d_subtype, d.d_detailed, d.d_channel, d.d_network, d.d_network_name, d.d_initiated, d.d_ccy, d.d_direction,
        d.d_main_type, d.d_client_type, d.d_client_sub, d.d_portfolio,
        d.d_crm_code, d.d_crm_name, d.d_crm_sector, d.d_crm_dept,
        d.d_inp_user, d.d_inp_name, d.d_inp_sector, d.d_inp_dept,
        d.d_trx_region, d.d_trx_region_name, d.d_trx_branch, d.d_trx_branch_name, d.d_acc_branch, d.d_acc_branch_name,
        d.d_bank, d.d_bank_label, d.d_bic, d.d_bic_name
    OPTION (RECOMPILE);

    -- a customer masked on any entry read (staff / private banking at that transaction) is masked on all of them:
    -- the name never shows next to the customer ID
    IF 'CUSTOMER' IN (@group1, @group2, @group3)
        UPDATE b
        SET    customer_name = m.masked_name
        FROM   #b AS b
        JOIN  (SELECT customer_id, masked_name = MAX(masked_name)
               FROM   #s
               WHERE  is_masked = 1 AND customer_id IS NOT NULL
               GROUP BY customer_id) AS m
          ON   m.customer_id = b.customer_id;

    /* ---- 10. Customers by number of transactions in the period (ACTIVITY_BAND) ----------- */
    IF 'ACTIVITY_BAND' IN (@group1, @group2, @group3)
    BEGIN
        WITH n AS (SELECT per, customer_id, cnt = SUM(trx_cnt) FROM #b WHERE customer_id IS NOT NULL GROUP BY per, customer_id)
        UPDATE b
        SET d_activity = CASE WHEN n.cnt <= 1 THEN 1 WHEN n.cnt <= 5 THEN 2 WHEN n.cnt <= 20 THEN 3
                              WHEN n.cnt <= 100 THEN 4 ELSE 5 END
        FROM #b AS b
        JOIN n ON n.per = b.per AND n.customer_id = b.customer_id;
    END;

    /* ---- 11. Top N customers / banks (first level = CUSTOMER / BANK), ranked on the current period ------- */
    CREATE TABLE #top (customer_id nvarchar(50) NOT NULL PRIMARY KEY, rn int NOT NULL);
    IF @group1 = 'CUSTOMER' AND @top_n > 0
        INSERT INTO #top (customer_id, rn)
        SELECT customer_id, ROW_NUMBER() OVER (ORDER BY SUM(IIF(per = 'C', amount_all, 0)) DESC, customer_id)
        FROM #b
        WHERE customer_id IS NOT NULL
        GROUP BY customer_id;

    -- the same for the banks (first level = BANK)
    CREATE TABLE #top_bank (bank nvarchar(200) NOT NULL PRIMARY KEY, rn int NOT NULL);
    IF @group1 = 'BANK' AND @top_n > 0
        INSERT INTO #top_bank (bank, rn)
        SELECT d_bank, ROW_NUMBER() OVER (ORDER BY SUM(IIF(per = 'C', amount_all, 0)) DESC, d_bank)
        FROM #b
        WHERE d_bank IS NOT NULL
        GROUP BY d_bank;

    /* ---- 12. Summary lines ----------------------------------------------------------------- */
    SELECT
        b.per, b.bucket_key, b.customer_id, bank = b.d_bank,
        b.trx_cnt, b.amount, b.amount_all, b.amount_eur, b.commission_all, b.max_amount_eur,
        g1key   = IIF(@group1 = 'NONE', N'~ALL', ISNULL(CASE @group1
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'NETWORK' THEN b.d_network
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'DIRECTION' THEN b.d_direction
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN b.d_portfolio
                    WHEN 'CRM' THEN b.d_crm_code
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN b.d_inp_user
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN b.d_trx_region
                    WHEN 'TRX_BRANCH' THEN b.d_trx_branch
                    WHEN 'ACC_BRANCH' THEN b.d_acc_branch
                    WHEN 'CUSTOMER' THEN CASE WHEN b.customer_id IS NULL THEN NULL WHEN @top_n > 0 AND ISNULL(t.rn, 2147483647) > @top_n THEN N'~OTHER' ELSE b.customer_id END
                    WHEN 'BANK' THEN CASE WHEN b.d_bank IS NULL THEN NULL WHEN @top_n > 0 AND ISNULL(tb.rn, 2147483647) > @top_n THEN N'~OTHER' ELSE b.d_bank END
                    WHEN 'BIC' THEN b.d_bic
                    WHEN 'ACTIVITY_BAND' THEN CAST(b.d_activity AS nvarchar(20))
                END, N'~NA')),
        g1label = IIF(@group1 = 'NONE', N'Total', CASE @group1
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'NETWORK' THEN IIF(b.d_network IS NULL, NULL, CONCAT(b.d_network, IIF(b.d_network_name IS NULL, N'', N' - ' + b.d_network_name)))
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'DIRECTION' THEN b.d_direction
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN N'Branch CRM' WHEN N'BKAM' THEN N'BBD KAM/CRM' ELSE N'Blank' END
                    WHEN 'CRM' THEN IIF(b.d_crm_code IS NULL, NULL, CONCAT(b.d_crm_code, IIF(b.d_crm_name IS NULL, N'', N' - ' + b.d_crm_name)))
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN IIF(b.d_inp_user IS NULL, NULL, CONCAT(b.d_inp_user, IIF(b.d_inp_name IS NULL, N'', N' - ' + b.d_inp_name)))
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN ISNULL(b.d_trx_region_name, b.d_trx_region)
                    WHEN 'TRX_BRANCH' THEN IIF(b.d_trx_branch IS NULL, NULL, CONCAT(b.d_trx_branch, IIF(b.d_trx_branch_name IS NULL, N'', N' - ' + b.d_trx_branch_name)))
                    WHEN 'ACC_BRANCH' THEN IIF(b.d_acc_branch IS NULL, NULL, CONCAT(b.d_acc_branch, IIF(b.d_acc_branch_name IS NULL, N'', N' - ' + b.d_acc_branch_name)))
                    WHEN 'CUSTOMER' THEN CASE WHEN b.customer_id IS NULL THEN NULL WHEN @top_n > 0 AND ISNULL(t.rn, 2147483647) > @top_n THEN N'Other customers' ELSE CONCAT(b.customer_id, IIF(b.customer_name IS NULL, N'', N' - ' + b.customer_name)) END
                    WHEN 'BANK' THEN CASE WHEN b.d_bank IS NULL THEN NULL WHEN @top_n > 0 AND ISNULL(tb.rn, 2147483647) > @top_n THEN N'Other banks' ELSE b.d_bank_label END
                    WHEN 'BIC' THEN IIF(b.d_bic IS NULL, NULL, CONCAT(b.d_bic, IIF(b.d_bic_name IS NULL, N'', N' - ' + b.d_bic_name)))
                    WHEN 'ACTIVITY_BAND' THEN CASE b.d_activity WHEN 1 THEN N'1 transaction' WHEN 2 THEN N'2 - 5 transactions' WHEN 3 THEN N'6 - 20 transactions' WHEN 4 THEN N'21 - 100 transactions' WHEN 5 THEN N'Over 100 transactions' END
                END),
        g1sort  = IIF(@group1 = 'NONE', 0, CASE @group1
                    WHEN 'DIRECTION' THEN CASE b.d_direction WHEN N'Incoming' THEN 1 WHEN N'Outgoing' THEN 2 END
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN 1 WHEN N'BKAM' THEN 2 ELSE 3 END
                    WHEN 'CUSTOMER' THEN IIF(@top_n > 0 AND b.customer_id IS NOT NULL AND ISNULL(t.rn, 2147483647) > @top_n, 1, 0)
                    WHEN 'BANK' THEN IIF(@top_n > 0 AND b.d_bank IS NOT NULL AND ISNULL(tb.rn, 2147483647) > @top_n, 1, 0)
                    WHEN 'ACTIVITY_BAND' THEN b.d_activity
                    ELSE 0
                END),
        g2key   = IIF(@group2 = 'NONE', N'~ALL', ISNULL(CASE @group2
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'NETWORK' THEN b.d_network
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'DIRECTION' THEN b.d_direction
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN b.d_portfolio
                    WHEN 'CRM' THEN b.d_crm_code
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN b.d_inp_user
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN b.d_trx_region
                    WHEN 'TRX_BRANCH' THEN b.d_trx_branch
                    WHEN 'ACC_BRANCH' THEN b.d_acc_branch
                    WHEN 'CUSTOMER' THEN b.customer_id
                    WHEN 'BANK' THEN b.d_bank
                    WHEN 'BIC' THEN b.d_bic
                    WHEN 'ACTIVITY_BAND' THEN CAST(b.d_activity AS nvarchar(20))
                END, N'~NA')),
        g2label = CASE @group2
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'NETWORK' THEN IIF(b.d_network IS NULL, NULL, CONCAT(b.d_network, IIF(b.d_network_name IS NULL, N'', N' - ' + b.d_network_name)))
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'DIRECTION' THEN b.d_direction
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN N'Branch CRM' WHEN N'BKAM' THEN N'BBD KAM/CRM' ELSE N'Blank' END
                    WHEN 'CRM' THEN IIF(b.d_crm_code IS NULL, NULL, CONCAT(b.d_crm_code, IIF(b.d_crm_name IS NULL, N'', N' - ' + b.d_crm_name)))
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN IIF(b.d_inp_user IS NULL, NULL, CONCAT(b.d_inp_user, IIF(b.d_inp_name IS NULL, N'', N' - ' + b.d_inp_name)))
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN ISNULL(b.d_trx_region_name, b.d_trx_region)
                    WHEN 'TRX_BRANCH' THEN IIF(b.d_trx_branch IS NULL, NULL, CONCAT(b.d_trx_branch, IIF(b.d_trx_branch_name IS NULL, N'', N' - ' + b.d_trx_branch_name)))
                    WHEN 'ACC_BRANCH' THEN IIF(b.d_acc_branch IS NULL, NULL, CONCAT(b.d_acc_branch, IIF(b.d_acc_branch_name IS NULL, N'', N' - ' + b.d_acc_branch_name)))
                    WHEN 'CUSTOMER' THEN IIF(b.customer_id IS NULL, NULL, CONCAT(b.customer_id, IIF(b.customer_name IS NULL, N'', N' - ' + b.customer_name)))
                    WHEN 'BANK' THEN b.d_bank_label
                    WHEN 'BIC' THEN IIF(b.d_bic IS NULL, NULL, CONCAT(b.d_bic, IIF(b.d_bic_name IS NULL, N'', N' - ' + b.d_bic_name)))
                    WHEN 'ACTIVITY_BAND' THEN CASE b.d_activity WHEN 1 THEN N'1 transaction' WHEN 2 THEN N'2 - 5 transactions' WHEN 3 THEN N'6 - 20 transactions' WHEN 4 THEN N'21 - 100 transactions' WHEN 5 THEN N'Over 100 transactions' END
                END,
        g2sort  = CASE @group2
                    WHEN 'DIRECTION' THEN CASE b.d_direction WHEN N'Incoming' THEN 1 WHEN N'Outgoing' THEN 2 END
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN 1 WHEN N'BKAM' THEN 2 ELSE 3 END
                    WHEN 'ACTIVITY_BAND' THEN b.d_activity
                    WHEN 'NONE' THEN NULL
                    ELSE 0
                END,
        g3key   = IIF(@group3 = 'NONE', N'~ALL', ISNULL(CASE @group3
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'NETWORK' THEN b.d_network
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'DIRECTION' THEN b.d_direction
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN b.d_portfolio
                    WHEN 'CRM' THEN b.d_crm_code
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN b.d_inp_user
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN b.d_trx_region
                    WHEN 'TRX_BRANCH' THEN b.d_trx_branch
                    WHEN 'ACC_BRANCH' THEN b.d_acc_branch
                    WHEN 'CUSTOMER' THEN b.customer_id
                    WHEN 'BANK' THEN b.d_bank
                    WHEN 'BIC' THEN b.d_bic
                    WHEN 'ACTIVITY_BAND' THEN CAST(b.d_activity AS nvarchar(20))
                END, N'~NA')),
        g3label = CASE @group3
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'NETWORK' THEN IIF(b.d_network IS NULL, NULL, CONCAT(b.d_network, IIF(b.d_network_name IS NULL, N'', N' - ' + b.d_network_name)))
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'DIRECTION' THEN b.d_direction
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN N'Branch CRM' WHEN N'BKAM' THEN N'BBD KAM/CRM' ELSE N'Blank' END
                    WHEN 'CRM' THEN IIF(b.d_crm_code IS NULL, NULL, CONCAT(b.d_crm_code, IIF(b.d_crm_name IS NULL, N'', N' - ' + b.d_crm_name)))
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN IIF(b.d_inp_user IS NULL, NULL, CONCAT(b.d_inp_user, IIF(b.d_inp_name IS NULL, N'', N' - ' + b.d_inp_name)))
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN ISNULL(b.d_trx_region_name, b.d_trx_region)
                    WHEN 'TRX_BRANCH' THEN IIF(b.d_trx_branch IS NULL, NULL, CONCAT(b.d_trx_branch, IIF(b.d_trx_branch_name IS NULL, N'', N' - ' + b.d_trx_branch_name)))
                    WHEN 'ACC_BRANCH' THEN IIF(b.d_acc_branch IS NULL, NULL, CONCAT(b.d_acc_branch, IIF(b.d_acc_branch_name IS NULL, N'', N' - ' + b.d_acc_branch_name)))
                    WHEN 'CUSTOMER' THEN IIF(b.customer_id IS NULL, NULL, CONCAT(b.customer_id, IIF(b.customer_name IS NULL, N'', N' - ' + b.customer_name)))
                    WHEN 'BANK' THEN b.d_bank_label
                    WHEN 'BIC' THEN IIF(b.d_bic IS NULL, NULL, CONCAT(b.d_bic, IIF(b.d_bic_name IS NULL, N'', N' - ' + b.d_bic_name)))
                    WHEN 'ACTIVITY_BAND' THEN CASE b.d_activity WHEN 1 THEN N'1 transaction' WHEN 2 THEN N'2 - 5 transactions' WHEN 3 THEN N'6 - 20 transactions' WHEN 4 THEN N'21 - 100 transactions' WHEN 5 THEN N'Over 100 transactions' END
                END,
        g3sort  = CASE @group3
                    WHEN 'DIRECTION' THEN CASE b.d_direction WHEN N'Incoming' THEN 1 WHEN N'Outgoing' THEN 2 END
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN 1 WHEN N'BKAM' THEN 2 ELSE 3 END
                    WHEN 'ACTIVITY_BAND' THEN b.d_activity
                    WHEN 'NONE' THEN NULL
                    ELSE 0
                END
    INTO #k
    FROM #b AS b
    LEFT JOIN #top AS t ON t.customer_id = b.customer_id
    LEFT JOIN #top_bank AS tb ON tb.bank = b.d_bank
    OPTION (RECOMPILE);

    -- Distinct banks in total (top N or not); 0 when no bank level was asked, without reading #k
    DECLARE @tbank_c int = 0, @tbank_p int = 0;
    IF @need_bank = 1
        SELECT @tbank_c = COUNT(DISTINCT IIF(per = 'C', bank, NULL)),
               @tbank_p = COUNT(DISTINCT IIF(per = 'P', bank, NULL))
        FROM #k;

    IF @dataset = 'SUMMARY'
    BEGIN
        WITH leaf AS
        (
            SELECT per, g1key, g2key, g3key,
                   g1label  = MAX(g1label),  g2label = MAX(g2label),  g3label = MAX(g3label),
                   g1sort   = MIN(g1sort),   g2sort  = MIN(g2sort),   g3sort  = MIN(g3sort),
                   trx      = SUM(trx_cnt),
                   vol_all  = SUM(amount_all),
                   vol_eur  = SUM(amount_eur),
                   vol_orig = SUM(amount),
                   comm     = SUM(commission_all),
                   max_eur  = MAX(max_amount_eur),
                   cust     = COUNT(DISTINCT customer_id)
            FROM #k
            GROUP BY per, g1key, g2key, g3key
        ),
        g1c AS
        (
            SELECT g1key,
                   cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
                   cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
            FROM #k
            GROUP BY g1key
        ),
        g2c AS
        (
            SELECT g1key, g2key,
                   cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
                   cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
            FROM #k
            GROUP BY g1key, g2key
        ),
        tc AS
        (
            SELECT cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
                   cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
            FROM #k
        )
        SELECT
            G1Key     = l.g1key,
            G1Label   = ISNULL(MAX(l.g1label), N'(not assigned)'),
            SortKey1  = CAST(IIF(l.g1key = N'~NA', 999, MIN(l.g1sort)) AS int),
            G2Key     = l.g2key,
            G2Label   = CASE WHEN @group2 = 'NONE' THEN NULL
                             ELSE ISNULL(MAX(l.g2label), N'(not assigned)') END,
            SortKey2  = CAST(IIF(l.g2key = N'~NA', 999, MIN(l.g2sort)) AS int),
            G3Key     = l.g3key,
            G3Label   = CASE WHEN @group3 = 'NONE' THEN NULL
                             ELSE ISNULL(MAX(l.g3label), N'(not assigned)') END,
            SortKey3  = CAST(IIF(l.g3key = N'~NA', 999, MIN(l.g3sort)) AS int),
            Trx_C     = CAST(SUM(IIF(l.per = 'C', l.trx, 0)) AS int),
            Trx_P     = CAST(SUM(IIF(l.per = 'P', l.trx, 0)) AS int),
            VolALL_C  = CAST(SUM(IIF(l.per = 'C', l.vol_all, 0)) AS decimal(19,2)),
            VolALL_P  = CAST(SUM(IIF(l.per = 'P', l.vol_all, 0)) AS decimal(19,2)),
            VolEUR_C  = CAST(SUM(IIF(l.per = 'C', l.vol_eur, 0)) AS decimal(19,2)),
            VolEUR_P  = CAST(SUM(IIF(l.per = 'P', l.vol_eur, 0)) AS decimal(19,2)),
            VolOrig_C = CAST(SUM(IIF(l.per = 'C', l.vol_orig, 0)) AS decimal(19,2)),
            Comm_C    = CAST(SUM(IIF(l.per = 'C', l.comm, 0)) AS decimal(19,2)),
            Comm_P    = CAST(SUM(IIF(l.per = 'P', l.comm, 0)) AS decimal(19,2)),
            MaxEUR_C  = CAST(MAX(IIF(l.per = 'C', l.max_eur, NULL)) AS decimal(19,2)),
            Cust_C    = CAST(SUM(IIF(l.per = 'C', l.cust, 0)) AS int),
            Cust_P    = CAST(SUM(IIF(l.per = 'P', l.cust, 0)) AS int),
            GCust_C   = CAST(MAX(g.cust_c) AS int),
            GCust_P   = CAST(MAX(g.cust_p) AS int),
            G2Cust_C  = CAST(MAX(g2.cust_c) AS int),
            G2Cust_P  = CAST(MAX(g2.cust_p) AS int),
            TCust_C   = CAST(MAX(t.cust_c) AS int),
            TCust_P   = CAST(MAX(t.cust_p) AS int),
            TBank_C   = @tbank_c,
            TBank_P   = @tbank_p
        FROM leaf AS l
        JOIN g1c  AS g  ON g.g1key = l.g1key
        JOIN g2c  AS g2 ON g2.g1key = l.g1key AND g2.g2key = l.g2key
        CROSS JOIN tc AS t
        GROUP BY l.g1key, l.g2key, l.g3key
        ORDER BY SortKey1, G1Label, SortKey2, G2Label, SortKey3, G3Label;
        RETURN;
    END;

    /* ---- 13. Trend: first level x month / quarter ----------------------------------------- */
    SELECT per, g1key, bucket_key, banks = COUNT(DISTINCT bank)      -- no rows when no bank level was asked
    INTO #kb
    FROM #k
    WHERE bank IS NOT NULL
    GROUP BY per, g1key, bucket_key;

    WITH cell AS
    (
        SELECT per, g1key, bucket_key,
               g1label = MAX(g1label), g1sort = MIN(g1sort),
               trx     = SUM(trx_cnt),
               vol_all = SUM(amount_all),
               vol_eur = SUM(amount_eur),
               comm    = SUM(commission_all),
               cust    = COUNT(DISTINCT customer_id)
        FROM #k
        GROUP BY per, g1key, bucket_key
    ),
    bc AS
    (
        SELECT bucket_key,
               cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
               cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
        FROM #k
        GROUP BY bucket_key
    ),
    g1c AS
    (
        SELECT g1key,
               cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
               cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
        FROM #k
        GROUP BY g1key
    ),
    tc AS
    (
        SELECT cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
               cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
        FROM #k
    )
    SELECT
        G1Key       = c.g1key,
        G1Label     = ISNULL(MAX(c.g1label), N'(not assigned)'),
        SortKey1    = CAST(IIF(c.g1key = N'~NA', 999, MIN(c.g1sort)) AS int),
        BucketKey   = c.bucket_key,
        BucketLabel = MAX(COALESCE(
                          CASE @time_grain WHEN 'MONTH'   THEN LEFT(d.MonthName, 3) + N' ' + CAST(d.YearId AS nvarchar(4))
                                           WHEN 'QUARTER' THEN d.QuarterName + N' ' + CAST(d.YearId AS nvarchar(4)) END,
                          CASE @time_grain WHEN 'MONTH'   THEN CONCAT(LEFT(DATENAME(MONTH, bd.first_day), 3), N' ', c.bucket_key / 100)
                                           ELSE CONCAT(N'Q', c.bucket_key % 10, N' ', c.bucket_key / 10) END)),
        Trx_C       = CAST(SUM(IIF(c.per = 'C', c.trx, 0)) AS int),
        Trx_P       = CAST(SUM(IIF(c.per = 'P', c.trx, 0)) AS int),
        VolALL_C    = CAST(SUM(IIF(c.per = 'C', c.vol_all, 0)) AS decimal(19,2)),
        VolALL_P    = CAST(SUM(IIF(c.per = 'P', c.vol_all, 0)) AS decimal(19,2)),
        VolEUR_C    = CAST(SUM(IIF(c.per = 'C', c.vol_eur, 0)) AS decimal(19,2)),
        VolEUR_P    = CAST(SUM(IIF(c.per = 'P', c.vol_eur, 0)) AS decimal(19,2)),
        Comm_C      = CAST(SUM(IIF(c.per = 'C', c.comm, 0)) AS decimal(19,2)),
        Comm_P      = CAST(SUM(IIF(c.per = 'P', c.comm, 0)) AS decimal(19,2)),
        Cust_C      = CAST(SUM(IIF(c.per = 'C', c.cust, 0)) AS int),
        Cust_P      = CAST(SUM(IIF(c.per = 'P', c.cust, 0)) AS int),
        BCust_C     = CAST(MAX(bc.cust_c) AS int),
        BCust_P     = CAST(MAX(bc.cust_p) AS int),
        G1Cust_C    = CAST(MAX(g.cust_c) AS int),
        G1Cust_P    = CAST(MAX(g.cust_p) AS int),
        TCust_C     = CAST(MAX(t.cust_c) AS int),
        TCust_P     = CAST(MAX(t.cust_p) AS int),
        Bank_C      = CAST(SUM(IIF(c.per = 'C', ISNULL(kb.banks, 0), 0)) AS int),
        Bank_P      = CAST(SUM(IIF(c.per = 'P', ISNULL(kb.banks, 0), 0)) AS int),
        TBank_C     = @tbank_c,
        TBank_P     = @tbank_p
    FROM cell AS c
    LEFT JOIN #kb AS kb ON kb.per = c.per AND kb.g1key = c.g1key AND kb.bucket_key = c.bucket_key
    JOIN bc   ON bc.bucket_key = c.bucket_key
    JOIN g1c  AS g ON g.g1key = c.g1key
    CROSS JOIN tc AS t
    CROSS APPLY (SELECT first_day = CASE @time_grain
                                        WHEN 'MONTH'   THEN DATEFROMPARTS(c.bucket_key / 100, c.bucket_key % 100, 1)
                                        WHEN 'QUARTER' THEN DATEFROMPARTS(c.bucket_key / 10, (c.bucket_key % 10 - 1) * 3 + 1, 1)
                                    END) AS bd
    LEFT JOIN ref.date AS d ON d.DateId = bd.first_day
    WHERE @time_grain IN ('MONTH', 'QUARTER')
    GROUP BY c.g1key, c.bucket_key
    ORDER BY SortKey1, G1Label, BucketKey;
END;

GO
--#END [rep].[usp_rpt_io_trx_summary]

--#BEGIN [rep].[usp_rpt_loans] | SQL_STORED_PROCEDURE | modified 2026-11-03 17:19:21 | chars 2820 | sha256 723B421ACAF4DE5AB2D5D823A0FC9003716DBC93CFE0765EDDA6F216AA722E97
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO



CREATE   PROCEDURE [rep].[usp_rpt_loans]
    @Report             VARCHAR(30)    = 'INVENTORY',  -- 'INVENTORY', 'OVERDRAFT', 'DAILY_DAYS_OVERDUE'
    @rpt_date           DATE           = NULL,         -- INVENTORY, OVERDRAFT
    @product_main_type  NVARCHAR(4000) = NULL,         -- INVENTORY: 'TERM LOAN,OVERDRAFT,...'; NULL = all types
    @Client_ID          VARCHAR(50)    = NULL,         -- DAILY_DAYS_OVERDUE
    @SsrsUserName       NVARCHAR(128)  = NULL          -- SSRS: =User!UserID
AS
BEGIN
    SET NOCOUNT ON;

    IF @Report IS NULL OR @Report NOT IN ('INVENTORY', 'OVERDRAFT', 'DAILY_DAYS_OVERDUE')
        THROW 60060, 'rep.usp_rpt_loans: @Report must be INVENTORY, OVERDRAFT or DAILY_DAYS_OVERDUE.', 1;

    EXEC sec.usp_begin_report_session @report_code    = 'RPT_LOANS',
                                      @ssrs_user_name = @SsrsUserName;

    /*-- INVENTORY: Loan Inventory --*/
    IF @Report = 'INVENTORY'
    BEGIN
        SELECT t.*
        FROM   rpt.vw_fact_daily_loans_Secured AS t
        WHERE  t.rpt_date = @rpt_date
          AND (@product_main_type IS NULL
               OR 
			   t.Product_Main_Type IN (SELECT LTRIM(RTRIM(s.value))
                                          FROM   STRING_SPLIT(@product_main_type, ',') AS s))
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- OVERDRAFT: Overdraft - Total Obligation - Days Overdue --*/
    IF @Report = 'OVERDRAFT'
    BEGIN
        SELECT
        rpt_date,
        Open_Branch_Code,
        Open_Branch,
        Client_ID,
        Client,
        product_id,
        Currency,
        Disb_Date,
        Maturity_Date,
        Limit_Approved,
        Principal,
        Principal_ALL,
        last_interest_penalities_capitalization_date,
        Total_Overdue,
        Status_BOA_Code,
        Status_BOA,
        Days_Overdue,
        Oba_Main_Type,
        Reporting_Oba_Client_Type
        FROM rpt.vw_fact_daily_loans_Secured A
        WHERE  A.rpt_date=@rpt_date AND Product_Main_Type IN ('OVERDRAFT','REVOLVING CREDIT CARD')
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- DAILY_DAYS_OVERDUE: Daily Days Overdue --*/

    IF @Report = 'DAILY_DAYS_OVERDUE'
    BEGIN
        SELECT
            rpt_date,
            client_id,
            client,
            Product_ID,
            Currency,
            Disbursment_Amount,
            Disbursment_Amount_ALL,
            Principal,
            Principal_ALL,
            Total_Outstanding,
            Total_Outstanding_ALL,
            Days_Overdue,
            Total_Overdue
        FROM rpt.vw_fact_daily_loans_Secured
        WHERE Client_ID =@Client_ID AND
        rpt_date >= DATEADD(MONTH, -2, DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1)) 
        ORDER BY rpt_date DESC
        OPTION (RECOMPILE);
        RETURN;
    END;
END;

GO
--#END [rep].[usp_rpt_loans]

--#BEGIN [rep].[usp_rpt_routing] | SQL_STORED_PROCEDURE | modified 2026-10-30 10:42:06 | chars 16719 | sha256 79EFBA6F6FE53517AD4EE578ADE7F1A76628B40B787D5B2BE07831D06C8CC457
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO



CREATE   PROCEDURE [rep].[usp_rpt_routing]
    @Report          VARCHAR(20),                 -- 'SUMMARY' or 'ANALYTICAL'
    @Dataset         VARCHAR(30)    = 'MAIN',     -- 'MAIN', 'LIST_SUBTYPE' ,'LIST_MAIN_TYPE'
    @Year            NVARCHAR(200),               -- years:        =Join(Parameters!Year.Value, "|")
    @Month           NVARCHAR(100)  = NULL,       -- months 1-12:  =Join(Parameters!Month.Value, "|")
    @Period          NVARCHAR(10)   = N'M',       -- 'M' month, 'Q' quarter, 'Y' year
    @Currency        NVARCHAR(100)  = NULL,       -- 'ALL|EUR':    =Join(Parameters!Currency.Value, "|")
    @TrxSubtype      NVARCHAR(MAX)  = NULL,       -- subtypes:     =Join(Parameters!TrxSubtype.Value, "|")
    @SummaryBy       NVARCHAR(20)   = NULL,       -- SUMMARY: KAM / BRANCH / CLIENT / CHANNEL / MONTH
	@MainClientType  NVARCHAR(MAX)  = NULL,       -- SUMMARY:      =Join(Parameters!MainClientType.Value, "|")
    @PortfolioType   NVARCHAR(100)  = NULL,       -- SUMMARY:      =Join(Parameters!PortfolioType.Value, "|")  (BCRM|BKAM|OTHER)
    @BranchSector    NVARCHAR(MAX)  = NULL,       -- SUMMARY:      =Join(Parameters!BranchSector.Value, "|")
    @CustomerSearch  NVARCHAR(200)  = NULL,       -- blank = all customers
    @KAMSearch       NVARCHAR(200)  = NULL,       -- blank = all KAMs
    @SsrsUserName    NVARCHAR(128)  = NULL        -- =User!UserID
AS
BEGIN
    SET NOCOUNT ON;

    IF @Report  IS NULL OR @Report  NOT IN ('SUMMARY', 'ANALYTICAL')
       OR @Dataset IS NULL OR @Dataset NOT IN ('MAIN', 'LIST_SUBTYPE', 'LIST_MAIN_TYPE')
        THROW 60070, 'rep.usp_rpt_routing: @Report must be SUMMARY or ANALYTICAL; @Dataset MAIN, LIST_SUBTYPE or LIST_MAIN_TYPE.', 1;

    DECLARE @write_log BIT = CASE WHEN @Dataset = 'MAIN' THEN 1 ELSE 0 END;

    EXEC sec.usp_begin_report_session @report_code    = 'RPT_ROUTING',
                                      @ssrs_user_name = @SsrsUserName,
                                      @write_log      = @write_log;

    /*==========================================================================
      SUMMARY / MAIN: dataset dsSummary in Routing_Summary
    ==========================================================================*/
    IF @Report = 'SUMMARY' AND @Dataset = 'MAIN'
    BEGIN

        ;WITH m AS
        (
            SELECT
                r.Customer_ID,
                r.Customer_Name,
                r.CRM_KAM_Name,
                r.CRM_KAM_Branch_Name,
                Channel     = ISNULL(r.trx_channel, N'(Blank)'),
				r.OBA_MainClient_Type,
                r.CRM_Portfolio_Type,
                r.[YEAR] AS TrxYear,
                x.MonthNo,
                PeriodKey   = CASE @Period
                    WHEN 'Y' THEN r.[YEAR] * 100
                    WHEN 'Q' THEN r.[YEAR] * 100 + (x.MonthNo + 2) / 3
                    ELSE          r.[YEAR] * 100 + x.MonthNo
                END,
                PeriodLabel = CASE @Period
                    WHEN 'Y' THEN CAST(r.[YEAR] AS nvarchar(4))
                    WHEN 'Q' THEN CONCAT(N'Q', (x.MonthNo + 2) / 3, N' ', r.[YEAR])
                    ELSE          CONCAT(x.MonthAbbr, N' ', r.[YEAR])
                END,
                /* 1 = the row's transaction subtype is ticked in the Transaction subtype filter */
                InSubtype   = CASE WHEN ISNULL(r.trx_subtype, N'(Blank)') IN (SELECT s.value FROM STRING_SPLIT(@TrxSubtype, '|') AS s) THEN 1 ELSE 0 END,
                x.Vol_ALL,
                x.Vol_EUR
            FROM rpt.vw_Routing_Secured AS r
            CROSS APPLY (VALUES
                ( 1, N'Jan', r.Volume_January_ALL, r.Volume_January_EUR),
                ( 2, N'Feb', r.Volume_February_ALL, r.Volume_February_EUR),
                ( 3, N'Mar', r.Volume_March_ALL, r.Volume_March_EUR),
                ( 4, N'Apr', r.Volume_April_ALL, r.Volume_April_EUR),
                ( 5, N'May', r.Volume_May_ALL, r.Volume_May_EUR),
                ( 6, N'Jun', r.Volume_June_ALL, r.Volume_June_EUR),
                ( 7, N'Jul', r.Volume_July_ALL, r.Volume_July_EUR),
                ( 8, N'Aug', r.Volume_August_ALL, r.Volume_August_EUR),
                ( 9, N'Sep', r.Volume_September_ALL, r.Volume_September_EUR),
                (10, N'Oct', r.Volume_October_ALL, r.Volume_October_EUR),
                (11, N'Nov', r.Volume_November_ALL, r.Volume_November_EUR),
                (12, N'Dec', r.Volume_December_ALL, r.Volume_December_EUR)
            ) AS x (MonthNo, MonthAbbr, Vol_ALL, Vol_EUR)
            WHERE r.[YEAR]  IN (SELECT TRY_CAST(s.value AS INT) FROM STRING_SPLIT(@Year, '|') AS s)            -- multi-select: years ticked by the user
              AND x.MonthNo IN (SELECT TRY_CAST(s.value AS INT) FROM STRING_SPLIT(@Month, '|') AS s)           -- multi-select: months ticked by the user (1-12)
              AND (x.Vol_ALL <> 0 OR x.Vol_EUR <> 0)
        ),
        k AS
        (
            /* latest Branch/Sector of each KAM in the selection */
            SELECT
                m.*,
                KAM_Branch = FIRST_VALUE(m.CRM_KAM_Branch_Name) OVER (PARTITION BY m.CRM_KAM_Name ORDER BY m.TrxYear DESC, m.MonthNo DESC ROWS UNBOUNDED PRECEDING)
            FROM m
        ),
        c AS
        (
            /* the client's latest details (latest selected month with transactions, all subtypes / channels) */
            SELECT
                k.*,
                L_Name       = FIRST_VALUE(k.Customer_Name)       OVER (PARTITION BY k.Customer_ID ORDER BY k.TrxYear DESC, k.MonthNo DESC ROWS UNBOUNDED PRECEDING),
                L_KAM        = FIRST_VALUE(k.CRM_KAM_Name)        OVER (PARTITION BY k.Customer_ID ORDER BY k.TrxYear DESC, k.MonthNo DESC ROWS UNBOUNDED PRECEDING),
                L_Branch     = FIRST_VALUE(k.CRM_KAM_Branch_Name) OVER (PARTITION BY k.Customer_ID ORDER BY k.TrxYear DESC, k.MonthNo DESC ROWS UNBOUNDED PRECEDING),
                L_KAM_Branch = FIRST_VALUE(k.KAM_Branch)          OVER (PARTITION BY k.Customer_ID ORDER BY k.TrxYear DESC, k.MonthNo DESC ROWS UNBOUNDED PRECEDING),
				 L_MainType   = FIRST_VALUE(k.OBA_MainClient_Type) OVER (PARTITION BY k.Customer_ID ORDER BY k.TrxYear DESC, k.MonthNo DESC ROWS UNBOUNDED PRECEDING),
                L_Portfolio  = FIRST_VALUE(k.CRM_Portfolio_Type)  OVER (PARTITION BY k.Customer_ID ORDER BY k.TrxYear DESC, k.MonthNo DESC ROWS UNBOUNDED PRECEDING)
            FROM k
        ),
        f AS
        (
            /* the chosen summary; selected subtypes and searches only */
            SELECT
                Dim1 = CASE @SummaryBy
                           WHEN 'KAM'     THEN ISNULL(c.L_KAM, N'(Blank)')
                           WHEN 'BRANCH'  THEN ISNULL(c.L_Branch, N'(Blank)')
                           WHEN 'CLIENT'  THEN CAST(c.Customer_ID AS nvarchar(100))
                           WHEN 'CHANNEL' THEN c.Channel
                           ELSE                c.PeriodLabel
                       END,
                Dim2 = CASE @SummaryBy
                           WHEN 'KAM'     THEN ISNULL(c.L_KAM_Branch, N'(Blank)')
                           WHEN 'CLIENT'  THEN ISNULL(c.L_Name, N'')
                           ELSE                N''
                       END,
                Dim3 = CASE WHEN @SummaryBy = 'CLIENT' THEN ISNULL(c.L_KAM, N'')    ELSE N'' END,
                Dim4 = CASE WHEN @SummaryBy = 'CLIENT' THEN ISNULL(c.L_Branch, N'') ELSE N'' END,
                DimOrder = CASE WHEN @SummaryBy = 'MONTH' THEN c.PeriodKey ELSE 0 END,
                c.Customer_ID,
                c.PeriodKey,
                c.PeriodLabel,
                c.Vol_ALL,
                c.Vol_EUR
            FROM c
            WHERE c.InSubtype = 1
              /* Customer search: blank = all customers, otherwise part of the ID or the (latest) name */
              AND (   NULLIF(@CustomerSearch, N'') IS NULL
                   OR CAST(c.Customer_ID AS nvarchar(100)) LIKE N'%' + @CustomerSearch + N'%'
                   OR c.L_Name LIKE N'%' + @CustomerSearch + N'%')
              /* KAM search: blank = all KAMs, otherwise part of the (latest) KAM name */
              AND (   NULLIF(@KAMSearch, N'') IS NULL
                   OR c.L_KAM LIKE N'%' + @KAMSearch + N'%')
              /* Main client type + portfolio type filters (the client's latest details) */
              AND ISNULL(c.L_MainType, N'(Blank)') IN (SELECT s.value FROM STRING_SPLIT(@MainClientType, '|') AS s)
              AND (CASE WHEN c.L_Portfolio IN ('BCRM', 'BKAM') THEN c.L_Portfolio ELSE 'OTHER' END) IN (SELECT s.value FROM STRING_SPLIT(@PortfolioType, '|') AS s)
        ),
        n AS
        (
            /* line totals for sorting + distinct client counts
               (DENSE_RANK up + DENSE_RANK down - 1 = number of distinct clients) */
            SELECT
                f.*,
                SortTotalEUR = SUM(f.Vol_EUR) OVER (PARTITION BY f.Dim1, f.Dim2, f.Dim3, f.Dim4),
                DimClients   = DENSE_RANK() OVER (PARTITION BY f.Dim1, f.Dim2, f.Dim3, f.Dim4 ORDER BY f.Customer_ID)
                             + DENSE_RANK() OVER (PARTITION BY f.Dim1, f.Dim2, f.Dim3, f.Dim4 ORDER BY f.Customer_ID DESC) - 1,
                TotalClients = DENSE_RANK() OVER (ORDER BY f.Customer_ID)
                             + DENSE_RANK() OVER (ORDER BY f.Customer_ID DESC) - 1
            FROM f
        )
        SELECT
            n.Dim1,
            n.Dim2,
            n.Dim3,
            n.Dim4,
            n.DimOrder,
            n.SortTotalEUR,
            n.DimClients,
            n.TotalClients,
            n.PeriodKey,
            n.PeriodLabel,
            cur.Currency,
            SUM(cur.Volume) AS Volume
        FROM n
        CROSS APPLY (VALUES (N'ALL', n.Vol_ALL), (N'EUR', n.Vol_EUR)) AS cur (Currency, Volume)
        WHERE cur.Currency IN (SELECT s.value FROM STRING_SPLIT(@Currency, '|') AS s)
        GROUP BY
            n.Dim1, n.Dim2, n.Dim3, n.Dim4, n.DimOrder, n.SortTotalEUR, n.DimClients, n.TotalClients,
            n.PeriodKey, n.PeriodLabel, cur.Currency
        HAVING SUM(cur.Volume) <> 0
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*==========================================================================
      ANALYTICAL / MAIN: dataset dsAnalytical in Routing_Analytical
    ==========================================================================*/
    IF @Report = 'ANALYTICAL' AND @Dataset = 'MAIN'
    BEGIN

        ;WITH m AS
        (
            SELECT
                r.Customer_ID,
                r.Customer_Name,
                r.CRM_KAM_Name,
                r.CRM_KAM_Branch_Name,
                r.OBA_Customer_Type_Code,
                r.[YEAR] AS TrxYear,
                x.MonthNo,
                PeriodKey   = CASE @Period
                    WHEN 'Y' THEN r.[YEAR] * 100
                    WHEN 'Q' THEN r.[YEAR] * 100 + (x.MonthNo + 2) / 3
                    ELSE          r.[YEAR] * 100 + x.MonthNo
                END,
                PeriodLabel = CASE @Period
                    WHEN 'Y' THEN CAST(r.[YEAR] AS nvarchar(4))
                    WHEN 'Q' THEN CONCAT(N'Q', (x.MonthNo + 2) / 3, N' ', r.[YEAR])
                    ELSE          CONCAT(x.MonthAbbr, N' ', r.[YEAR])
                END,
                /* 1 = the row's transaction subtype is ticked in the Transaction subtype filter */
                InSubtype   = CASE WHEN ISNULL(r.trx_subtype, N'(Blank)') IN (SELECT s.value FROM STRING_SPLIT(@TrxSubtype, '|') AS s) THEN 1 ELSE 0 END,
                x.Vol_ALL,
                x.Vol_EUR
            FROM rpt.vw_Routing_Secured AS r
            CROSS APPLY (VALUES
                ( 1, N'Jan', r.Volume_January_ALL, r.Volume_January_EUR),
                ( 2, N'Feb', r.Volume_February_ALL, r.Volume_February_EUR),
                ( 3, N'Mar', r.Volume_March_ALL, r.Volume_March_EUR),
                ( 4, N'Apr', r.Volume_April_ALL, r.Volume_April_EUR),
                ( 5, N'May', r.Volume_May_ALL, r.Volume_May_EUR),
                ( 6, N'Jun', r.Volume_June_ALL, r.Volume_June_EUR),
                ( 7, N'Jul', r.Volume_July_ALL, r.Volume_July_EUR),
                ( 8, N'Aug', r.Volume_August_ALL, r.Volume_August_EUR),
                ( 9, N'Sep', r.Volume_September_ALL, r.Volume_September_EUR),
                (10, N'Oct', r.Volume_October_ALL, r.Volume_October_EUR),
                (11, N'Nov', r.Volume_November_ALL, r.Volume_November_EUR),
                (12, N'Dec', r.Volume_December_ALL, r.Volume_December_EUR)
            ) AS x (MonthNo, MonthAbbr, Vol_ALL, Vol_EUR)
            WHERE r.[YEAR]  IN (SELECT TRY_CAST(s.value AS INT) FROM STRING_SPLIT(@Year, '|') AS s)            -- multi-select: years ticked by the user
              AND x.MonthNo IN (SELECT TRY_CAST(s.value AS INT) FROM STRING_SPLIT(@Month, '|') AS s)           -- multi-select: months ticked by the user (1-12)
              AND (x.Vol_ALL <> 0 OR x.Vol_EUR <> 0)
        ),
        c AS
        (
            /* Details from the latest selected month with transactions (all subtypes) */
            SELECT
                m.Customer_ID,
                Customer_Name          = FIRST_VALUE(m.Customer_Name)          OVER (PARTITION BY m.Customer_ID ORDER BY m.TrxYear DESC, m.MonthNo DESC ROWS UNBOUNDED PRECEDING),
                CRM_KAM_Name           = FIRST_VALUE(m.CRM_KAM_Name)           OVER (PARTITION BY m.Customer_ID ORDER BY m.TrxYear DESC, m.MonthNo DESC ROWS UNBOUNDED PRECEDING),
                CRM_KAM_Branch_Name    = FIRST_VALUE(m.CRM_KAM_Branch_Name)    OVER (PARTITION BY m.Customer_ID ORDER BY m.TrxYear DESC, m.MonthNo DESC ROWS UNBOUNDED PRECEDING),
                OBA_Customer_Type_Code = FIRST_VALUE(m.OBA_Customer_Type_Code) OVER (PARTITION BY m.Customer_ID ORDER BY m.TrxYear DESC, m.MonthNo DESC ROWS UNBOUNDED PRECEDING),
                /* used by "Sort customers by: Volume" - selected subtypes only */
                CustomerTotalEUR       = SUM(CASE WHEN m.InSubtype = 1 THEN m.Vol_EUR ELSE 0 END) OVER (PARTITION BY m.Customer_ID),
                m.PeriodKey,
                m.PeriodLabel,
                m.InSubtype,
                m.Vol_ALL,
                m.Vol_EUR
            FROM m
        )
        SELECT
            c.Customer_ID,
            c.Customer_Name,
            c.CRM_KAM_Name,
            c.CRM_KAM_Branch_Name,
            c.PeriodKey,
            c.PeriodLabel,
            cur.Currency,
            SUM(cur.Volume) AS Volume,
            c.CustomerTotalEUR
        FROM c
        CROSS APPLY (VALUES (N'ALL', c.Vol_ALL), (N'EUR', c.Vol_EUR)) AS cur (Currency, Volume)
        WHERE c.InSubtype = 1                        -- volumes of the selected subtypes only

          /* Customer search: blank = all customers, otherwise part of the ID or the (latest) name */
          AND (   NULLIF(@CustomerSearch, N'') IS NULL
               OR CAST(c.Customer_ID AS nvarchar(100)) LIKE N'%' + @CustomerSearch + N'%'
               OR c.Customer_Name LIKE N'%' + @CustomerSearch + N'%')
          /* KAM search: blank = all KAMs, otherwise part of the (latest) KAM name */
          AND (   NULLIF(@KAMSearch, N'') IS NULL
               OR c.CRM_KAM_Name LIKE N'%' + @KAMSearch + N'%')
          AND cur.Currency IN (SELECT s.value FROM STRING_SPLIT(@Currency, '|') AS s)
        GROUP BY
            c.Customer_ID,
            c.Customer_Name,
            c.CRM_KAM_Name,
            c.CRM_KAM_Branch_Name,
            c.PeriodKey,
            c.PeriodLabel,
            cur.Currency,
            c.CustomerTotalEUR
        HAVING SUM(cur.Volume) <> 0
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*==========================================================================
      DROP-DOWN LISTS: they read the secured view, so they need the viewer's identity
    ==========================================================================*/
    /*-- LIST_SUBTYPE: dataset dsTrxSubtype (same query in both reports) --*/
    IF @Dataset = 'LIST_SUBTYPE'
    BEGIN
        SELECT DISTINCT ISNULL(r.trx_subtype, N'(Blank)') AS Value
        FROM rpt.vw_Routing_Secured AS r
        WHERE r.[YEAR] IN (SELECT TRY_CAST(s.value AS INT) FROM STRING_SPLIT(@Year, '|') AS s)
        ORDER BY Value
        OPTION (RECOMPILE);
        RETURN;
    END;


	    /*-- LIST_MAIN_TYPE: dataset dsMainClientType in Routing_Summary --*/
    IF @Dataset = 'LIST_MAIN_TYPE'
    BEGIN
        /* Values for the 'Main client type' filter (selected years). */
        SELECT DISTINCT ISNULL(r.OBA_MainClient_Type, N'(Blank)') AS Value
        FROM rpt.vw_Routing_Secured AS r
        WHERE r.[YEAR] IN (SELECT TRY_CAST(s.value AS INT) FROM STRING_SPLIT(@Year, '|') AS s)
        ORDER BY Value
        OPTION (RECOMPILE);
        RETURN;
    END;
END;

GO
--#END [rep].[usp_rpt_routing]

--#BEGIN [rep].[usp_rpt_trx_detailed] | SQL_STORED_PROCEDURE | modified 2026-12-24 11:05:47 | chars 102766 | sha256 F65F435EF13CFA9AA5371EB5ACE3157A29BFE94640066E837718D23F133FCED9
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO









/* =====================================================================================
   rep.usp_rpt_trx_detailed  -  all detailed transaction reports (one block per report)
   -------------------------------------------------------------------------------------
   Changed 06-Nov-2026
   - Client type and CRM / KAM (@ClientView): TRX = as at the transaction (the view's columns, as
     before); END = as at the end of the period chosen: @BookDateTo, at most the last loaded book
     date, resolved by rep.usp_client_as_at - the same procedure rep.usp_rpt_trx_summary uses.
     Only the client type and CRM / KAM columns change; the rows of the report never do.
     Offered by: HIGH_VALUE, CASH, INCOMING, OUTGOING, INTERNAL_TRANSFER, STANDING_ORDER,
     DIRECT_DEBIT, EBANKING, MT101, POS_ECOMMERCE, SMART_CASH, SWIFT, ECOMMERCE.
     Not by ATM, POS, BRANCH (terminal / teller reports: always as at the transaction).
   - INTERNAL_TRANSFER: the filters of its summary reports (@MainClientTypes, @PortfolioTypes,
     @ExcludeOwnAccounts) on the primary customer (ref.trx_type_rid.primary_client), the customer
     filters on the primary customer too, and Primary_Customer_ID for the customer count - so the
     detail gives the same figures as CIT Transactions / Managers / Customers.
   - Commission currency is the currency code (it showed the numeric code when there was a commission).
   - CASH / ATM: CRM / KAM name and account currency taken from the view (the extra lookups gave
     blank names and could repeat rows); CASH keeps customers whose client type is not mapped.
   - INCOMING / OUTGOING: Exchange_Rate is the rate itself (was text rounded to 2 decimals).
   - SWIFT: transactions without a detailed type can be selected ('(Blank)', as in INCOMING / OUTGOING).
   - BRANCH: the branch and input user lists leave out branch 001, like the report.
   - New datasets: INFO (date used for "end of period"), LIST_MAINCLIENT_TYPE; the INTERNAL_TRANSFER
     type list comes from ref.trx_type_rid (fast, always valid for drill-through).
   Changed 19-Nov-2026
   - INTERNAL_TRANSFER, "as at the end of the period": the primary customer takes its end-of-period
     client type and CRM / KAM only if it is still a customer then (a main type, not 103 = non-customer);
     otherwise it keeps its position at the transaction - the one that passed the report's rule. So no
     row shows a non-customer as primary customer; the rows of the report never change.
   - INTERNAL_TRANSFER / LIST_MAINCLIENT_TYPE: without the non-customer main type (103) and without
     "Not assigned"; every main type the prompt offers = no filter (as in the summary procedure), so a row
     without a main type (only possible with a gap in ref.DimMappClient) still counts.
   ===================================================================================== */
CREATE       PROCEDURE [rep].[usp_rpt_trx_detailed]
    @Report         VARCHAR(30),                 -- see the list above
    @Dataset        VARCHAR(30)    = 'MAIN',     -- 'MAIN' = the report's data; 'LIST_...' = a drop-down list
    @BookDateFrom   DATE,                        -- every report
    @BookDateTo     DATE,                        -- every report
    @Subtypes       NVARCHAR(MAX)  = NULL,       -- trx_subtype list:        Cash @T, E-Banking @T, MT101 @Type
    @DetailedTypes  NVARCHAR(MAX)  = NULL,       -- trx_detailed_type list:  SWIFT @Type   (E-Banking: optional)
    @Channels       NVARCHAR(MAX)  = NULL,       -- channel list:            Cash @CH
    @OnUs           NVARCHAR(100)  = NULL,       -- 'Yes' / 'No' list:       ATM @OnUs, POS @R
	@Branches       NVARCHAR(MAX)  = NULL,       -- branch id list:          Branch @Branch
    @InputUsers     NVARCHAR(MAX)  = NULL,       -- input user names list:   Branch @User
    @CustomerID     NVARCHAR(100)  = NULL,       -- Cash ('' or NULL = all)
    @Currency       NVARCHAR(4000) = NULL,       -- currency list:           High Value @Currency
    @Amount         DECIMAL(18, 3) = NULL,       -- High Value @Amount
    @customername   NVARCHAR(MAX) = NULL,
    @SsrsUserName   NVARCHAR(128)  = NULL,       -- =User!UserID
    @ClientView     VARCHAR(10)    = 'TRX',      -- client type and CRM / KAM: 'TRX' as at the transaction, 'END' as at the end of the period
    @MainClientTypes NVARCHAR(4000) = NULL,      -- Internal Transfer: main client type list (| separated, 'Not assigned' = none)
    @PortfolioTypes NVARCHAR(4000) = NULL,       -- Internal Transfer: BCRM / BKAM / OTHER list
    @ExcludeOwnAccounts BIT        = 0,           -- Internal Transfer: 1 = leave out transfers between own accounts
	@SearchText     NVARCHAR(200)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @Report IS NULL OR @Dataset IS NULL
       OR NOT (   (@Dataset IN ('MAIN', 'INFO') AND @Report IN ('HIGH_VALUE', 'CASH', 'INCOMING', 'OUTGOING', 'INTERNAL_TRANSFER', 'STANDING_ORDER', 'DIRECT_DEBIT', 'ATM',
                                                     'BRANCH', 'EBANKING', 'MT101', 'POS', 'POS_ECOMMERCE', 'SMART_CASH', 'SWIFT', 'ECOMMERCE'))
               OR (@Report = 'ATM'      AND @Dataset = 'LIST_ONUS')
               OR (@Report = 'BRANCH'   AND @Dataset = 'LIST_INPUT_USER')
               OR (@Report = 'EBANKING' AND @Dataset = 'LIST_SUBTYPE')
               OR (@Report = 'SWIFT'    AND @Dataset = 'LIST_DETAILED_TYPE')
               OR (@Report = 'OUTGOING' AND @Dataset IN ('LIST_DETAILED_TYPE', 'LIST_CHANNEL'))   -- ADDED
               OR (@Report = 'INCOMING' AND @Dataset = 'LIST_DETAILED_TYPE')                      -- ADDED
               OR (@Report = 'INTERNAL_TRANSFER' AND @Dataset IN ('LIST_SUBTYPE', 'LIST_MAINCLIENT_TYPE'))
			   OR (@Report = 'BRANCH'   AND @Dataset = 'LIST_BRANCH'))
        THROW 60040, 'rep.usp_rpt_trx: unknown @Report / @Dataset combination.', 1;

    -- Drop-down lists set the identity too (they read the secured view) but do
    -- not write an audit row: one row per report run, from the MAIN dataset.
    DECLARE @write_log BIT = CASE WHEN @Dataset = 'MAIN' THEN 1 ELSE 0 END;

    EXEC sec.usp_begin_report_session @report_code    = 'RPT_CTT',
                                      @ssrs_user_name = @SsrsUserName,
                                      @write_log      = @write_log;

    /* Client type and CRM / KAM: 'END' = as at the end of the period = @BookDateTo, at most the last
       loaded book date (the date the summary reports use for the same option). */
    SET @ClientView         = CASE WHEN @ClientView IN ('END', 'TODAY') THEN 'END' ELSE 'TRX' END;
    SET @MainClientTypes    = NULLIF(@MainClientTypes, N'');
    -- Internal Transfer: every main type the prompt offers = no filter (same rule as rep.usp_rpt_trx_summary)
    IF @Report = 'INTERNAL_TRANSFER' AND @MainClientTypes IS NOT NULL
       AND NOT EXISTS (SELECT d.OBA_MAINCLIENT_TYPE FROM ref.DimMappClient AS d
                       WHERE ISNULL(d.OBA_MAINCLIENT_TYPE_CODE, '') <> '103' AND d.OBA_MAINCLIENT_TYPE IS NOT NULL
                       EXCEPT
                       SELECT s.value FROM STRING_SPLIT(@MainClientTypes, '|') AS s)
        SET @MainClientTypes = NULL;
    SET @PortfolioTypes     = NULLIF(@PortfolioTypes, N'');
    SET @ExcludeOwnAccounts = ISNULL(@ExcludeOwnAccounts, 0);
	SET @SearchText         = NULLIF(TRIM(@SearchText), N'');

    DECLARE @data_to date = (SELECT MAX(book_dt) FROM rep.trx_summary_daily);
    DECLARE @as_at   date = CASE WHEN @data_to IS NOT NULL AND @BookDateTo > @data_to THEN @data_to ELSE @BookDateTo END;

    IF @Dataset = 'INFO'
    BEGIN
        SELECT As_At_Date = CAST(@as_at AS datetime),
               Data_To    = CAST(@data_to AS datetime);
        RETURN;
    END;

    -- customers of the report rows -> client type and CRM / KAM as at @as_at (rep.usp_client_as_at)
    CREATE TABLE #client_as_at
    (
        customer_key        bigint         NOT NULL PRIMARY KEY,
        customer_name       nvarchar(400)  NULL,
        client_id_type      varchar(50)    NULL,
        crm_code            nvarchar(50)   NULL,
        crm_name            nvarchar(400)  NULL,
        crm_portfolio       nvarchar(100)  NULL,
        crm_sector_code     nvarchar(100)  NULL,
        crm_sector          nvarchar(400)  NULL,
        crm_department_code nvarchar(100)  NULL,
        crm_department      nvarchar(400)  NULL
    );

    -- client types, one row per id (same as rep.usp_rpt_trx_summary)
    SELECT id                       = d.id,
           OBA_MAINCLIENT_TYPE      = MAX(d.OBA_MAINCLIENT_TYPE),
           OBA_CLIENT_TYPE          = MAX(d.OBA_CLIENT_TYPE),
           OBA_SUBCLIENT_TYPE       = MAX(d.OBA_SUBCLIENT_TYPE),
           OBA_MAINCLIENT_TYPE_CODE = MAX(d.OBA_MAINCLIENT_TYPE_CODE)
    INTO #dmc
    FROM ref.DimMappClient AS d
    WHERE @ClientView = 'END'
    GROUP BY d.id;

    /*==========================================================================
      REPORT DATA (@Dataset = 'MAIN'): one block per report script
    ==========================================================================*/
    /*-- HIGH_VALUE: Customer High Value Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'HIGH_VALUE'
    BEGIN
        SELECT

                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_channel                                                               AS Channel
               ,a.prod_desc_cbs                                                         AS Product_Description
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                     AS Transaction_Currency
               ,a.trx_amount_all_eod                                                     AS Transaction_Amount_ALL
               ,a.trx_amount_eur                      AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code ELSE a.commission_ccy
                END                                                                     AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_amount                                                          AS Debit_Amount
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                  AS Debit_crm_managing_name
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_amount                                                         AS Credit_Amount
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                  AS Credit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
        INTO #r_hv

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.client_activity=1
            AND a.client_initiated=1
            AND a.book_dt between  @BookDateFrom AND @BookDateTo
            AND a.trx_amount > @Amount
             and a.trx_currency_code   IN (SELECT s.value FROM STRING_SPLIT(@Currency, '|') AS s)
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_hv UNION SELECT k_cre FROM #r_hv) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id     = ed.crm_code,
                Debit_crm_managing_name   = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_crm_managing_id    = ec.crm_code,
                Credit_crm_managing_name  = ec.crm_name
            FROM #r_hv AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_hv DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_hv;
        RETURN;
    END;

    /*-- CASH: Customer Cash Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'CASH'
    BEGIN
        SELECT
                a.input_dt                                                                                        AS Input_Date
               ,a.book_dt                                                                                         AS Book_Date
               ,a.trx_type                                                                                        AS Transaction_Main_Name
               ,a.trx_subtype                                                                                     AS Transaction_Type_Name
               ,a.trx_channel                                                                                         AS Transaction_Channel
               ,a.trx_detailed_type                                                                               AS Transaction_SubType_Name
               ,a.trx_branch_id                                                                                   AS Transaction_Branch_ID
               ,a.trx_branch_name                                                                                AS Transaction_Branch_Name
               ,a.trx_amount                                                                                      AS Transaction_Amount
               ,a.trx_currency_code                                                                                     AS Transaction_Currency
               ,a.trx_amount_all_eod                                                                               AS Transaction_Amount_ALL
               ,a.trx_amount_eur                                                                                  AS Transaction_Amount_EUR
               ,ISNULL(a.commission_fee,0.00)                                                                    AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
               ,ISNULL(a.commission_fee_all,0.00)                                                                AS Commission_Amount_ALL
               ,leg.Account_Branch                                                                                AS Account_Branch
               ,leg.Account_ID                                                                                    AS Account_ID
               ,leg.Account_Ccy_Code                                                                              AS Account_Currency
               ,leg.Booked_amount                                                                                 AS Booked_amount
               ,leg.Customer_ID                                                                                   AS Customer_ID
               ,leg.Customer_Name                                                                                 AS Customer_Name
               ,mm.OBA_MAINCLIENT_TYPE                                                                            AS Customer_Main_type
               ,mm.oba_client_type                                                                                AS Customer_Type
               ,leg.crm_managing_id                                                                               AS crm_managing_id
               ,leg.crm_managing_name                                                                             AS crm_managing_name
               ,a.trx_id
               ,case leg.Customer_Name
					when 'STAFF' then 'Staff Transaction'
					when 'PRIVATE BANKING' then 'PB Transaction'
					else a.trx_desc
				end as trx_desc
               ,leg.Leg_Type                                                                                      AS Leg_Type -- 'Debit' / 'Credit';
			   ,a.cash_ordering_customer_id
			   ,case leg.Customer_Name
					when 'STAFF' then 'STAFF'
					when 'PRIVATE BANKING' then 'PRIVATE BANKING'
					else a.cash_ordering_customer_name
				end as cash_ordering_customer_name
               ,leg.customer_key                                                       AS k_leg
        INTO #r_cash

        FROM rpt.vw_fact_daily_trx_Secured a

        -- Pivot debit/credit into one row each per transaction
        CROSS APPLY (VALUES
            ('Debit',  a.debit_acc_branch_id,  a.debit_account_id,  a.debit_ccy_code,  a.debit_amount,  a.debit_customer_id,  a.debit_customer_name,  a.id_cl_deb, a.crm_managing_id_deb,  a.debit_crm_managing_name,  a.debit_customer_key),
            ('Credit', a.credit_acc_branch_id, a.credit_account_id, a.credit_ccy_code, a.credit_amount, a.credit_customer_id, a.credit_customer_name, a.id_cl_cr,  a.crm_managing_id_cred, a.credit_crm_managing_name, a.credit_customer_key) )
            leg (Leg_Type, Account_Branch, Account_ID, Account_Ccy_Code, Booked_amount, Customer_ID, Customer_Name, id_cl, crm_managing_id, crm_managing_name, customer_key)

        -- client type of the leg's customer (LEFT JOIN: a customer whose client type is not mapped is kept)
        LEFT JOIN ref.DimMappClient mm
            ON mm.id = leg.id_cl

        WHERE a.trx_status = 'V'
            AND a.client_activity = 1
            AND a.client_initiated = 1
            AND a.trx_type_code = 'CSH'
            AND leg.Customer_ID <> '010557227'
            AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
            AND a.trx_subtype IN (SELECT s.value FROM STRING_SPLIT(@Subtypes, '|') AS s)
            AND a.trx_channel IN (SELECT s.value FROM STRING_SPLIT(@Channels, '|') AS s)
            AND (@CustomerID IS NULL OR @CustomerID = '' OR leg.Customer_ID = @CustomerID )
			AND (@SearchText IS NULL
                 OR leg.Customer_Name             LIKE N'%' + @SearchText + N'%'
                 OR a.cash_ordering_customer_name LIKE N'%' + @SearchText + N'%'
                 OR a.trx_desc                    LIKE N'%' + @SearchText + N'%')
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_leg FROM #r_cash) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Customer_Main_type = ml.OBA_MAINCLIENT_TYPE,
                Customer_Type      = ml.OBA_CLIENT_TYPE,
                crm_managing_id    = el.crm_code,
                crm_managing_name  = el.crm_name
            FROM #r_cash AS r
            LEFT JOIN #client_as_at AS el ON el.customer_key = r.k_leg
            LEFT JOIN #dmc          AS ml ON ml.id = el.client_id_type;
        END;

        ALTER TABLE #r_cash DROP COLUMN k_leg;
        SELECT * FROM #r_cash;
        RETURN;
    END;

    /*-- INCOMING: Incoming Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'INCOMING'
    BEGIN
        SELECT
          a.book_dt																						AS Book_Date,
          a.value_dt																					AS Value_Date,
          a.trx_subtype																					AS Transaction_Type_Name,
          a.trx_detailed_type																			AS Transaction_Detailedtype_Name,   -- CHANGED: alias was Transaction_Subtype_Name
          a.prod_code_cbs																				AS Transaction_ProductCode_Name,
          a.trx_amount																					AS Transaction_Amount,
          a.trx_currency_code																			AS Transaction_Currency,
          a.fx_rate																						AS Exchange_Rate,
          a.trx_amount_all_eod																			AS Transaction_Amount_ALL,
          a.trx_amount_eur																				AS Transaction_Amount_EUR,
          a.credit_acc_branch_id																		AS Credit_Account_Branch,
          a.credit_acc_branch_name																		AS Credit_Account_Branch_Name,
          a.credit_account_id																			AS Credit_Account_ID,
          a.credit_ccy_code																				AS Credit_Account_Currency,
          a.credit_customer_id																			AS Credit_Customer_ID,
          a.credit_customer_name																		AS Credit_Customer_Name,
          a.credit_oba_mainclient_type																	AS Credit_Customer_Main_type,
          a.credit_oba_subclient_type																	AS Credit_Customer_SubType,
          a.crm_managing_id_cred																		AS Credit_CRM_Managing_ID,
          a.credit_crm_managing_name																	AS Credit_CRM_Managing_Name,
          a.cred_crm_sector																				AS Sector_Branch,
          a.beneficiary_iban																			AS Beneficiary_IBAN,
          CONCAT(
            a.creditor_address_1,
            ' ',
            a.creditor_address_2,
            ' ',
            a.creditor_address_3
          )																								AS Creditor_Address,
          a.correspondent_bank_id																		AS Correspondent_Bank_ID,
          a.correspondent_bank_name																		AS Correspondent_Bank_Name, 
          a.ordering_bank_id																			AS Ordering_Bank_ID,
          a.ordering_bank_name																			AS Ordering_Bank_Name,
          a.ordering_customer																			AS Ordering_Customer,
          a.ordering_iban																				AS Ordering_iban,
          CONCAT(
            a.debtor_address_1,
            ' ',
            a.debtor_address_2,
            ' ',
            a.debtor_address_3
          )																								AS Debtor_Address,
          a.debtor_country_name																			AS Debtor_Country,
          CASE
            WHEN a.is_cross_bordered = 1 THEN 'Yes'
            ELSE 'No'
          END																							AS Is_Cross_Bordered,
          a.trx_id																						AS Transaction_ID,
          a.external_trx_id																				AS External_Transaction_ID,
          a.charge_bearer																				AS Charge_bearer,
          ISNULL(a.charge_fee_all, 0)																	AS Charge_fee_all,
          ISNULL(a.charge_fee, 0)																		AS Charge_fee,
          a.charge_ccy_code																				AS Charge_ccy,
		  a.commission_fee                                                                              AS Commission_Amount,
		  a.commission_fee_all                                                                          AS Commission_Amount_ALL,
		  a.commission_ccy                                                                              AS Commission_Currency,
          a.trx_desc																					AS Transaction_Description,
          a.input_user_id																				AS Input_User_ID,
          a.input_user_name																				AS Input_user_name,
          a.valid_user_id																				AS Valid_User_ID,
          a.valid_user_name																				AS Valid_User_Name,
		  a.prod_desc_cbs																				AS Product_Description,
          a.credit_customer_key                                                                         AS k_cre,
		  a.initial_dts
        INTO #r_inc
        FROM
          rpt.vw_fact_daily_trx_Secured a

        WHERE
          a.trx_status = 'V'
          AND a.client_activity = '1'
          AND a.client_initiated = '1'
          AND a.trx_subtype_code = 'INC'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
          -- ADDED: optional filters of Incoming Transactions Detailed (NULL / '' = all)
          AND (@DetailedTypes IS NULL
               OR ISNULL(a.trx_detailed_type, N'(Blank)') IN (SELECT d.value FROM STRING_SPLIT(@DetailedTypes, '|') AS d))
          AND (NULLIF(TRIM(@CustomerID), '') IS NULL OR TRIM(a.credit_customer_id) = TRIM(@CustomerID))
          AND (NULLIF(TRIM(@customername), '') IS NULL OR a.credit_customer_name LIKE '%' + TRIM(@customername) + '%')
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_cre FROM #r_inc) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                Credit_Customer_SubType   = mc.OBA_SUBCLIENT_TYPE,
                Credit_CRM_Managing_ID    = ec.crm_code,
                Credit_CRM_Managing_Name  = ec.crm_name,
                Sector_Branch             = ec.crm_sector
            FROM #r_inc AS r
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_inc DROP COLUMN k_cre;
        SELECT * FROM #r_inc;
        RETURN;
    END;

    /*-- OUTGOING: Outgoing Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'OUTGOING'
    BEGIN
        SELECT  a.book_dt                                                                            AS Book_Date
               ,a.value_dt                                                                           as Value_Date
               ,a.trx_subtype                                                                        AS Transaction_Type_Name
               ,a.trx_detailed_type                                                                  AS Transaction_Detailedtype_Name   -- CHANGED: alias was Transaction_Subtype_Name
               ,a.prod_code_cbs                                                                      AS Transaction_ProductCode_Name
               ,a.trx_channel                                                                        as Transaction_Channel
               ,a.trx_branch_id                                                                      AS Transaction_Branch_ID
               ,a.trx_branch_name                                                                    AS Transaction_Branch_Name
               ,a.trx_amount                                                                         AS Transaction_Amount
               ,a.trx_currency_code                                                                  AS Transaction_Currency
               ,a.fx_rate                                                                            AS Exchange_Rate
               ,a.trx_amount_all_eod                                                                 AS Transaction_Amount_ALL
               ,a.trx_amount_eur                                                                     AS Transaction_Amount_EUR
               ,a.debit_acc_branch_id                                                                AS Debit_Account_Branch
               ,a.debit_acc_branch_name                                                              AS Debit_Account_Branch_Name
               ,a.debit_account_id                                                                   AS Debit_Account_ID
               ,a.debit_ccy_code                                                                     AS Debit_Account_Currency
               ,a.debit_customer_id                                                                  AS Debit_Customer_ID
               ,a.debit_customer_name                                                                AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                          AS Debit_Customer_Main_type
               ,a.debit_oba_subclient_type                                                           AS Debit_Customer_SubType
               ,a.crm_managing_id_deb                                                                AS Debit_CRM_Managing_ID
               ,a.debit_crm_managing_name                                                            AS Debit_CRM_Managing_Name
               ,a.deb_crm_sector																	 AS Sector_Branch
               ,a.ordering_iban                                                                      AS Ordering_IBAN
               ,concat(a.debtor_address_1,' ',a.debtor_address_2,' ',a.debtor_address_3)             AS Debtor_Address
               ,a.correspondent_bank_id                                                              as Correspondent_Bank_ID
               ,a.correspondent_bank_name                                                            as Correspondent_Bank_Name
               ,a.beneficiary_bank_id                                                                AS Beneficiary_Bank_ID
               ,a.beneficiary_bank_name                                                              AS Beneficiary_Bank_Name
               ,a.beneficiary_customer                                                               AS Beneficiary_Customer
               ,a.beneficiary_iban                                                                   AS Beneficiary_IBAN
               ,concat(a.creditor_address_1,' ',a.creditor_address_2,' ',a.creditor_address_3)       AS Creditor_Address
               ,a.creditor_country_name                                                              AS Creditor_Country
               ,CASE WHEN a.is_cross_bordered = '1' THEN 'Yes'  ELSE 'No' END Is_Cross_Bordered
               ,a.trx_id                                                                             AS Transaction_ID
               ,a.external_trx_id                                                                    AS External_Transaction_ID
               ,a.charge_bearer                                                                      AS Charge_bearer
               ,ISNULL(a.charge_fee_all, 0)															 AS Charge_fee_all
			   ,ISNULL(a.charge_fee, 0)																 AS Charge_fee
               ,a.charge_ccy_code                                                                    AS Charge_ccy
			   ,a.commission_fee                                                                     AS Commission_Amount
			   ,a.commission_fee_all                                                                 AS Commission_Amount_ALL
			   ,a.commission_ccy                                                                     AS Commission_Currency
               ,a.trx_desc                                                                           AS Transaction_Description
               ,a.sec_ref_no                                                                         as Source_Code_Reference_no
               ,a.counterparty_value_date                                                            as Counterparty_Value_Date
               ,a.input_user_id                                                                      as Input_User_ID
               ,a.input_user_name                                                                    AS Input_user_name
               ,a.valid_user_id                                                                      AS Valid_User_ID
               ,a.valid_user_name                                                                    AS Valid_user_name
			   ,a.prod_desc_cbs																		 AS Product_Description
               ,a.debit_customer_key                                                   AS k_deb
        INTO #r_out

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
        AND a.client_activity = 1
        AND a.client_initiated = 1
        AND a.trx_subtype_code = 'OUT'
        AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        -- ADDED: optional filters of Outgoing Transactions Detailed (NULL / '' = all)
        AND (@DetailedTypes IS NULL
             OR ISNULL(a.trx_detailed_type, N'(Blank)') IN (SELECT d.value FROM STRING_SPLIT(@DetailedTypes, '|') AS d))
        AND (@Channels IS NULL
             OR ISNULL(a.trx_channel, N'(Blank)') IN (SELECT c.value FROM STRING_SPLIT(@Channels, '|') AS c))
        AND (NULLIF(TRIM(@CustomerID), '') IS NULL OR TRIM(a.debit_customer_id) = TRIM(@CustomerID))
        AND (NULLIF(TRIM(@customername), '') IS NULL OR a.debit_customer_name LIKE '%' + TRIM(@customername) + '%')
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_out) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_SubType   = md.OBA_SUBCLIENT_TYPE,
                Debit_CRM_Managing_ID    = ed.crm_code,
                Debit_CRM_Managing_Name  = ed.crm_name,
                Sector_Branch            = ed.crm_sector
            FROM #r_out AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type;
        END;

        ALTER TABLE #r_out DROP COLUMN k_deb;
        SELECT * FROM #r_out;
        RETURN;
    END;

    /*-- INTERNAL_TRANSFER: Customer Internal Transfer Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'INTERNAL_TRANSFER'
    BEGIN
        SELECT
                a.input_dt                                                                                                                  AS Input_Date
               ,a.book_dt                                                                                                                   AS Book_Date
               ,a.trx_branch_id                                                                                                             AS Transaction_Branch_ID
               ,a.trx_branch_name                                                                                                          AS Transaction_Branch_Name
               ,a.trx_id                                                                                                                    AS Transaction_ID
               ,a.trx_channel                                                                                                                   AS Channel
               ,a.trx_subtype                                                                                                               AS Transaction_Type_Name
               ,a.trx_detailed_type                                                                                                         AS Transaction_Detailedtype_Name   -- CHANGED: alias was Transaction_Subtype_Name
			   ,a.trx_desc_cbs                                                                                                              as Transaction_Description_CBS
               ,a.trx_amount                                                                                                                AS Transaction_Amount
               ,a.trx_currency_code                                                                                                         AS Transaction_Currency
               ,a.trx_amount_all_eod                                                                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                                   AS Transaction_Amount_EUR
               ,a.commission_fee                                                                                                            AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END       AS Commission_Currency
               ,a.commission_fee_all                                                                                                        AS Commission_Amount_ALL
               ,a.debit_account_id                                                                                                          AS Debit_Account_ID
               ,a.debit_customer_id                                                                                                         AS Debit_Customer_ID
               ,a.debit_customer_name                                                                                                       AS Debit_Customer_Name
               ,a.debit_amount                                                                                                              AS Debit_Amount
               ,a.debit_ccy_code                                                                                                             AS Debit_Currency
               ,a.debit_oba_mainclient_type                                                                                               AS Debit_Customer_Main_Type
               ,a.debit_oba_subclient_type                                                                                                AS Debit_Customer_SubType
               ,a.crm_managing_id_deb                                                                                                       AS Debit_CRM_CODE
               ,a.debit_crm_managing_name                                                                                      AS Debit_CRM_NAME
               ,a.credit_account_id                                                                                                         AS Credit_Account_ID
               ,a.credit_customer_id                                                                                                        AS Credit_Customer_ID
               ,a.credit_customer_name                                                                                                      AS Credit_Customer_Name
               ,a.credit_amount                                                                                                             AS Credit_Amount
               ,a.credit_ccy_code                                                                                                            AS Credit_Currency
               ,a.credit_oba_mainclient_type                                                                                              AS Credit_Customer_Main_Type
               ,a.credit_oba_subclient_type                                                                                               AS Credit_Customer_SubType
               ,a.crm_managing_id_cred                                                                                                      AS Credit_CRM_CODE
               ,a.credit_crm_managing_name                                                                                      AS Credit_CRM_NAME
               ,a.input_user_id                                                                                                             AS Input_UserID
               ,a.input_user_name                                                                                    AS Input_UserName
               ,a.valid_user_id                                                                                                             AS Validate_UserID
               ,a.valid_user_name                                                                                   AS Validate_User_Name
               ,a.trx_desc                                                                                                                AS Transaction_Description
               ,CASE a.rid_primary_client WHEN 'C' THEN a.credit_customer_id WHEN 'D' THEN a.debit_customer_id END                        AS Primary_Customer_ID
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
               ,a.rid_primary_client                                                   AS p_role
               ,a.pcl_oba_mainclient_type                                              AS p_main_type
               ,CASE a.rid_primary_client WHEN 'C' THEN a.cred_crm_portfolio_type WHEN 'D' THEN a.deb_crm_portfolio_type END AS p_portfolio
        INTO #r_it

        FROM [rpt].[vw_fact_daily_trx_Secured] a

        WHERE a.trx_status = 'V'
            AND a.trx_type_code = 'INTT'
            AND a.client_activity = '1'
            AND a.trx_subtype_code not in ('BINT', 'LON', 'DEV')
			AND a.pcl_oba_mainclient_type_code <> '103'
            AND a.trx_subtype IN (SELECT s.value FROM STRING_SPLIT(@Subtypes, '|') AS s)
			AND NOT (a.trx_detailed_type_code = 'SAL' AND a.credit_oba_subclient_type_code = '1010')
               -- customer filters on the primary customer (the debit customer for every Internal Transfer type of the RID)
               AND (
                    NULLIF(TRIM(@customerid), '') IS NULL
                    OR TRIM(CASE a.rid_primary_client WHEN 'C' THEN a.credit_customer_id WHEN 'D' THEN a.debit_customer_id END) = TRIM(@customerid)
                )
                AND (
                    NULLIF(TRIM(@customername), '') IS NULL
                    OR CASE a.rid_primary_client WHEN 'C' THEN a.credit_customer_name WHEN 'D' THEN a.debit_customer_name END LIKE '%' + TRIM(@customername) + '%'
                )
               AND (@ExcludeOwnAccounts = 0 OR ISNULL(a.is_same_cust, 0) = 0)
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_it UNION SELECT k_cre FROM #r_it) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            -- the primary customer takes its end-of-period position only if it is still a customer then (a main
            -- type, not 103 = non-customer); otherwise it keeps its position at the transaction, the one that passed
            -- the report's rule. The other customer of the transfer: always as at the end of the period, as before.
            UPDATE r
            SET Debit_Customer_Main_Type  = IIF(f.deb_end = 1, md.OBA_MAINCLIENT_TYPE, r.Debit_Customer_Main_Type),
                Debit_Customer_SubType    = IIF(f.deb_end = 1, md.OBA_SUBCLIENT_TYPE,  r.Debit_Customer_SubType),
                Debit_CRM_CODE            = IIF(f.deb_end = 1, ed.crm_code,            r.Debit_CRM_CODE),
                Debit_CRM_NAME            = IIF(f.deb_end = 1, ed.crm_name,            r.Debit_CRM_NAME),
                Credit_Customer_Main_Type = IIF(f.cre_end = 1, mc.OBA_MAINCLIENT_TYPE, r.Credit_Customer_Main_Type),
                Credit_Customer_SubType   = IIF(f.cre_end = 1, mc.OBA_SUBCLIENT_TYPE,  r.Credit_Customer_SubType),
                Credit_CRM_CODE           = IIF(f.cre_end = 1, ec.crm_code,            r.Credit_CRM_CODE),
                Credit_CRM_NAME           = IIF(f.cre_end = 1, ec.crm_name,            r.Credit_CRM_NAME),
                p_main_type               = CASE r.p_role WHEN 'C' THEN IIF(f.cre_end = 1, mc.OBA_MAINCLIENT_TYPE, r.p_main_type)
                                                          WHEN 'D' THEN IIF(f.deb_end = 1, md.OBA_MAINCLIENT_TYPE, r.p_main_type) END,
                p_portfolio               = CASE r.p_role WHEN 'C' THEN IIF(f.cre_end = 1, ec.crm_portfolio, r.p_portfolio)
                                                          WHEN 'D' THEN IIF(f.deb_end = 1, ed.crm_portfolio, r.p_portfolio) END
            FROM #r_it AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type
            CROSS APPLY (SELECT deb_end = IIF(r.p_role = 'D' AND NOT (ISNULL(md.OBA_MAINCLIENT_TYPE_CODE, '103') <> '103'
                                                                       AND md.OBA_MAINCLIENT_TYPE IS NOT NULL), 0, 1),
                                cre_end = IIF(r.p_role = 'C' AND NOT (ISNULL(mc.OBA_MAINCLIENT_TYPE_CODE, '103') <> '103'
                                                                       AND mc.OBA_MAINCLIENT_TYPE IS NOT NULL), 0, 1)) AS f;
        END;

        -- filters of the summary reports, on the primary customer, as at the transaction or the end of the period
        DELETE FROM #r_it
        WHERE NOT (    (@MainClientTypes IS NULL OR ISNULL(p_main_type, N'Not assigned') IN (SELECT s.value FROM STRING_SPLIT(@MainClientTypes, '|') AS s))
                   AND (@PortfolioTypes  IS NULL OR CASE WHEN p_portfolio IN (N'BCRM', N'BKAM') THEN p_portfolio ELSE N'OTHER' END
                                                    IN (SELECT s.value FROM STRING_SPLIT(@PortfolioTypes, '|') AS s)));

        ALTER TABLE #r_it DROP COLUMN k_deb, k_cre, p_role, p_main_type, p_portfolio;
        SELECT * FROM #r_it;
        RETURN;
    END;

    IF @Dataset = 'MAIN' AND @Report IN ('STANDING_ORDER', 'DIRECT_DEBIT')
    BEGIN
        SELECT
            a.input_dt                                             AS Input_Date,
            a.book_dt                                               AS Book_Date,
            a.trx_subtype                                            AS Transaction_Type_Name,
            a.trx_detailed_type                                      AS Transaction_Subtype_Name,
            a.trx_branch_id                                          AS Transaction_Branch_ID,
            a.trx_amount                                             AS Transaction_Amount,
            a.trx_currency_code                                            AS Transaction_Currency,
            a.trx_amount_all_eod                                         AS Transaction_Amount_ALL,
            a.trx_amount_eur                                 AS Transaction_Amount_EUR,
            isnull(a.commission_fee, '0.00')                        AS Commission_Amount,
            CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency,
            isnull(a.commission_fee_all, '0.00')                    AS Commission_Amount_ALL,
            a.debit_acc_branch_id as Debit_Account_Branch,
            a.debit_account_id as Debit_Account_ID,
            a.debit_ccy_code    as Debit_Account_Currency,   -- FIX: was a.credit_ccy_code (the credit side's currency)
            a.debit_amount as Debit_Amount,
            a.debit_customer_id  as Debit_Customer_ID,
            a.debit_customer_name as Debit_Customer_Name,
            a.debit_oba_mainclient_type as Debit_Customer_Main_type,
            a.debit_oba_client_type as Debit_Customer_Type,
            a.crm_managing_id_deb as Debit_CRM_Code,
            a.debit_crm_managing_name as Debit_CRM_Name,
            a.credit_acc_branch_id as Credit_Account_Branch,
            a.credit_account_id as Credit_Account_ID,
            a.credit_ccy_code   as Credit_Account_Currency,
            a.credit_amount as Credit_Amount,
            a.credit_customer_id  as Credit_Customer_ID,
            a.credit_customer_name as Credit_Customer_Name,
            a.credit_oba_mainclient_type as Credit_Customer_Main_type,
            a.credit_oba_client_type as credit_Customer_Type,
            a.crm_managing_id_cred as Credit_CRM_Code,
            a.credit_crm_managing_name AS Credit_CRM_NAME,
            a.trx_id AS Transaction_id,
            a.debit_customer_key  AS k_deb,
            a.credit_customer_key AS k_cre
        INTO #r_sodd
        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'AUTOMATIC'
          AND ((@Report = 'STANDING_ORDER' AND a.trx_detailed_type_code = 'SO')
            OR (@Report = 'DIRECT_DEBIT'   AND a.trx_detailed_type_code = 'UP'))
          AND a.client_activity = '1'
           AND a.client_initiated = '1'
        and a.book_dt between @BookDateFrom and @BookDateTo
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_sodd UNION SELECT k_cre FROM #r_sodd) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_CRM_Code            = ed.crm_code,
                Debit_CRM_Name            = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_CRM_Code           = ec.crm_code,
                Credit_CRM_NAME           = ec.crm_name
            FROM #r_sodd AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_sodd DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_sodd;
        RETURN;
    END;

    /*-- ATM: Customer ATM Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'ATM'
    BEGIN
        SELECT
              a.input_dt                                                                 AS Input_Date
             ,a.book_dt                                                                  AS Book_Date
             ,CASE WHEN a.is_us_on_us = 1 THEN 'Yes'
                   WHEN a.is_others_on_us = 1 THEN 'Yes' ELSE 'No' END                   AS On_Us_Indicator
             ,a.trx_subtype                                                              AS Transaction_Type_Name
             ,a.trx_detailed_type                                                        AS Transaction_Subtype_Name
             ,a.trx_amount                                                               AS Transaction_Amount
             ,a.trx_currency_code                                                                AS Transaction_Currency
             ,a.trx_amount_all_eod                                                           AS Transaction_Amount_ALL
             ,a.trx_amount_eur                                                          AS Transaction_Amount_EUR
             ,ISNULL(a.commission_fee, 0.00)                                            AS Commission_Amount
             , CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
             ,ISNULL(a.commission_fee_all, 0.00)                                       AS Commission_Amount_ALL
             ,leg.Account_Branch                                                        AS Account_Branch
             ,leg.Account_Ccy_Code                                                      AS Account_Currency
             ,leg.Account_ID                                                            AS Account_ID
             ,ISNULL(leg.Settlement_Amount, a.trx_amount)                               AS Settlement_Amount
             ,leg.Customer_ID                                                           AS Customer_ID
             ,leg.customer_name                                                          AS Customer_Name
             ,m.OBA_MAINCLIENT_TYPE                                                     AS OBA_MAINCLIENT_TYPE
             ,m.oba_client_type                                                         AS OBA_Customer_Type
             ,leg.crm_managing_id                                                        AS crm_managing_id
             ,leg.crm_managing_name                                                     AS crm_managing_name
             ,a.trx_id                                                                  AS Transaction_id
             ,CASE WHEN a.is_us_on_us = 1 OR a.is_others_on_us = 1
                   THEN a.card_terminal_id ELSE NULL END                                     AS ATM_id
             ,CASE WHEN a.is_us_on_us = 1 OR a.is_others_on_us = 1
                   THEN a.atm_cash_gl_account ELSE NULL END                                AS ATM_Gl_account
             ,a.atm_terminal_address AS terminal_address   -- the RDL field is terminal_address
             ,case when a.is_others_on_us=1 then 'Other On US'
                   when  a.is_us_on_us=1 then 'Us on Us'
                   else 'Us on Others' end as Issuer_Acquirer_Relationship

         FROM rpt.vw_fact_daily_trx_Secured a
         CROSS APPLY (VALUES (
             CASE WHEN a.is_others_on_us = 1 then null
                  when a.primary_cl_key =a.debit_customer_key THEN a.debit_acc_branch_id ELSE a.credit_acc_branch_id END,

             CASE WHEN a.is_others_on_us = 1 then null
                  WHEN a.primary_cl_key =a.debit_customer_key THEN a.debit_account_id     ELSE a.credit_account_id     END,

             CASE WHEN a.is_others_on_us = 1 then null
                  WHEN a.primary_cl_key =a.debit_customer_key THEN CASE WHEN a.debit_ccy  IS NOT NULL THEN a.debit_ccy_code  ELSE a.trx_currency_code END
                                        ELSE CASE WHEN a.credit_ccy IS NOT NULL THEN a.credit_ccy_code ELSE a.trx_currency_code END END,
             CASE WHEN a.is_others_on_us = 1 then null
                  WHEN a.primary_cl_key =a.debit_customer_key THEN a.debit_amount         ELSE a.credit_amount         END,

             CASE WHEN a.primary_cl_key =a.debit_customer_key THEN a.debit_customer_id    ELSE a.credit_customer_id    END,
             CASE WHEN a.primary_cl_key =a.debit_customer_key THEN a.debit_customer_name   ELSE a.credit_customer_name   END,
             CASE WHEN a.primary_cl_key =a.debit_customer_key THEN a.id_cl_deb   ELSE a.id_cl_cr   END,
             CASE WHEN a.primary_cl_key =a.debit_customer_key THEN a.crm_managing_id_deb   ELSE a.crm_managing_id_cred   END,
             CASE WHEN a.primary_cl_key =a.debit_customer_key THEN a.debit_crm_managing_name ELSE a.credit_crm_managing_name END
         )) leg (Account_Branch, Account_ID, Account_Ccy_Code, Settlement_Amount, Customer_ID, Customer_Name, Customer_ID_Type, crm_managing_id, crm_managing_name )

         LEFT JOIN ref.DimMappClient m
             ON m.id = leg.Customer_ID_Type

         WHERE a.trx_status = 'V'
             AND a.trx_channel = 'ATM'
         AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        AND (CASE WHEN a.is_us_on_us = 1 THEN 'Yes'
                 WHEN a.is_others_on_us = 1 THEN 'Yes' ELSE 'No' END) IN (SELECT s.value FROM STRING_SPLIT(@OnUs, '|') AS s)
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- BRANCH: Customer Branch Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'BRANCH'
    BEGIN
        SELECT
                a.initial_dts                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_branch_id                                                         AS Transaction_Branch_ID
               ,a.trx_branch_name                                                      AS Transaction_Branch_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                             AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                        AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               , CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END    AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_acc_branch_id                                                   AS Debit_Account_Branch
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.credit_acc_branch_id                                                  AS Credit_Account_Branch
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.trx_id                                                                AS Transaction_id
               ,CASE WHEN a.client_initiated = 1 THEN 'Yes'  ELSE 'No' END              AS Customer_Initiated_Indicator
               ,a.cash_ordering_customer_id                                             AS Cash_ordering_customer_id
			   ,a.cash_ordering_customer_name
               ,a.input_user_id
               ,a.input_user_name                               AS input_user_name
               ,a.valid_user_id
               ,a.valid_user_name                                AS valid_user_name
               ,a.trx_desc                                                             AS Transaction_Description

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'BRANCH'
          AND a.client_activity = '1'
          and a.client_initiated='1'
          and a.trx_detailed_type_code<>'CPC'
          and (a.debit_customer_id <> '010557227' or a.credit_customer_id <> '010557227')
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
		  AND a.trx_branch_id    IN (SELECT s.value FROM STRING_SPLIT(@Branches, '|') AS s) AND a.trx_branch_id <> '001'
          AND a.input_user_name  IN (SELECT s.value FROM STRING_SPLIT(@InputUsers, '|') AS s )
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- EBANKING: Customer E-Banking Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'EBANKING'
    BEGIN
        SELECT
                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                        AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               , CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END     AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_amount                                                          AS Debit_Amount
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_acc_branch_id                                                   AS Debit_Account_Branch
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                  AS Debit_crm_managing_name
               ,a.credit_acc_branch_id                                                  AS credit_acc_branch_id
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_amount                                                         AS Credit_Amount
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                 AS Credit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.trx_desc                                                           AS Transaction_Description
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
        INTO #r_eb

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
            AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
            AND  a.trx_channel = 'E-BANKING'

            AND (@Subtypes      IS NULL OR a.trx_subtype       IN (SELECT s.value FROM STRING_SPLIT(@Subtypes, '|') AS s))   -- FIX: was b. (no alias b in this query)
            
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_eb UNION SELECT k_cre FROM #r_eb) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id     = ed.crm_code,
                Debit_crm_managing_name   = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_crm_managing_id    = ec.crm_code,
                Credit_crm_managing_name  = ec.crm_name
            FROM #r_eb AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_eb DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_eb;
        RETURN;
    END;

    /*-- MT101: Customer MT101 Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'MT101'
    BEGIN
        SELECT

                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                        AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                  AS Debit_crm_managing_name
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                  AS Credit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
        INTO #r_mt

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'MT101'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
            AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
            AND  a.trx_subtype IN (SELECT s.value FROM STRING_SPLIT(@Subtypes, '|') AS s)
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_mt UNION SELECT k_cre FROM #r_mt) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id     = ed.crm_code,
                Debit_crm_managing_name   = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_crm_managing_id    = ec.crm_code,
                Credit_crm_managing_name  = ec.crm_name
            FROM #r_mt AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_mt DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_mt;
        RETURN;
    END;

    /*-- POS: Customer POS Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'POS'
    BEGIN
        SELECT

                a.input_dt                                                                             AS Input_Date
               ,a.book_dt                                                                              AS Book_Date
               ,CASE WHEN a.is_us_on_us = 1 THEN 'Yes'
                     WHEN a.is_others_on_us = 1 THEN 'Yes'  ELSE 'No' END                              AS On_US_Indicator
               ,a.trx_subtype                                                                          AS Transaction_Type_Name
               ,a.trx_detailed_type                                                                    AS Transaction_Subtype_Name
               ,a.trx_amount                                                                           AS Transaction_Amount
               ,a.trx_currency_code                                                                            AS Transaction_Currency
               ,a.trx_amount_all_eod                                                                       AS Transaction_Amount_ALL
               ,a.trx_amount_eur                                        AS Transaction_Amount_EUR
               ,ISNULL(a.commission_fee,'0.00')                                                       AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END                  AS Commission_Currency
               ,ISNULL(a.commission_fee_all,'0.00')                                                   AS Commission_Amount_ALL
               ,case when a.[primary_client] = a.[credit_customer_id] then 'Credit Customer' else 'Debit Customer' end AS Commission_Charged_To
               ,a.debit_account_id                                                                     AS Debit_Account_ID
               ,a.debit_ccy_code                                                                            AS Debit_Currency
               ,a.debit_amount                                                                         AS Debit_Amount
               ,a.debit_customer_id                                                                    AS Debit_Customer_ID
               ,a.debit_customer_name                                                                  AS Debit_Customer_Name   -- FIX: was a.debit_customer_id
               ,a.credit_account_id                                                                    AS Credit_Account_ID
               ,a.credit_ccy_code                                                                            AS Credit_Currency
               ,a.credit_amount                                                                        AS Credit_Amount
               ,a.credit_customer_id                                                                   AS Credit_Customer_ID
               ,a.credit_customer_name                                                                 AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                                 AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                                     AS Credit_Customer_Type
               ,a.crm_managing_id_cred                                                                 AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                                 AS Credit_crm_managing_name
               ,a.trx_id                                                                               AS Transaction_id
               ,CASE WHEN a.is_us_on_us = 1 OR a.is_others_on_us = 1 THEN a.pos_terminal_id  ELSE NULL END AS POS_Id
               ,a.merchant_dba_name                                                                   AS Merchant_Name
        ,case when a.is_us_on_us=1 then 'ON US'
        when a.is_us_on_others=1 then 'ON US'
        else 'OFF US' END AS  ISSUER

        ,a.card_brand

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'POS'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
            AND a.trx_detailed_type_code <> 'PPM'
            AND a.book_dt >= @BookDateFrom
            AND a.book_dt < DATEADD(DAY, 1, @BookDateTo)
            AND (CASE WHEN a.is_us_on_us = 1 THEN 'Yes'
                     WHEN a.is_others_on_us = 1 THEN 'Yes'  ELSE 'No' END) IN (SELECT s.value FROM STRING_SPLIT(@OnUs, '|') AS s)
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- POS_ECOMMERCE: Customer POS E-COMMERCE Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'POS_ECOMMERCE'
    BEGIN
        SELECT

                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                       AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_amount                                                          AS Debit_Amount
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                  AS Debit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.trx_desc                                                            as Transaction_Desc
               ,a.debit_customer_key                                                   AS k_deb
        INTO #r_pe

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'POS/INTERNET'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
            AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_pe) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type      = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id    = ed.crm_code,
                Debit_crm_managing_name  = ed.crm_name
            FROM #r_pe AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type;
        END;

        ALTER TABLE #r_pe DROP COLUMN k_deb;
        SELECT * FROM #r_pe;
        RETURN;
    END;

    /*-- SMART_CASH: Customer SMART CASH MACHINE Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'SMART_CASH'
    BEGIN
        SELECT
                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                                                AS Transaction_Amount_EUR
			   ,a.trx_branch_id
			   ,a.trx_branch_name
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               , CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_account_id                                                      AS Debit_Account_ID
			   ,a.debit_acc_branch_name
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                   AS Debit_crm_managing_name   -- FIX: was a.credit_crm_managing_name
               ,a.credit_acc_branch_id
			   ,a.credit_acc_branch_name
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                 AS Credit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.trx_desc                                                            as Transaction_description
               ,a.rfid_card_number
               ,a.rfid_card_user
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
        INTO #r_sc

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'SMART CASH MACHINE'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
           AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_sc UNION SELECT k_cre FROM #r_sc) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id     = ed.crm_code,
                Debit_crm_managing_name   = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_crm_managing_id    = ec.crm_code,
                Credit_crm_managing_name  = ec.crm_name
            FROM #r_sc AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_sc DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_sc;
        RETURN;
    END;

    /*-- SWIFT: Customer SWIFT Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'SWIFT'
    BEGIN
        SELECT

                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                        AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               , CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency   -- commission_ccy = currency code (commission_ccy_code is the numeric code)
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                 AS Debit_crm_managing_name
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                  AS Credit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
                 ,a.trx_desc                                                            AS Transaction_Description   -- the RDL's DataField is Transaction_Description
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
        INTO #r_sw
        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'SWIFT'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
            AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
            AND ISNULL(a.trx_detailed_type, N'(Blank)') IN (SELECT s.value FROM STRING_SPLIT(@DetailedTypes, '|') AS s)
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_sw UNION SELECT k_cre FROM #r_sw) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id     = ed.crm_code,
                Debit_crm_managing_name   = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_crm_managing_id    = ec.crm_code,
                Credit_crm_managing_name  = ec.crm_name
            FROM #r_sw AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_sw DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_sw;
        RETURN;
    END;

    /*-- ECOMMERCE: Customer E-COMMERCE Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'ECOMMERCE'
    BEGIN
        SELECT

                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                        AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_amount                                                          AS Debit_Amount
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                 AS Debit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.trx_desc
               ,a.debit_customer_key                                                   AS k_deb
        INTO #r_ec

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'INTERNET'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
        AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_ec) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type      = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id    = ed.crm_code,
                Debit_crm_managing_name  = ed.crm_name
            FROM #r_ec AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type;
        END;

        ALTER TABLE #r_ec DROP COLUMN k_deb;
        SELECT * FROM #r_ec;
        RETURN;
    END;

    /*==========================================================================
      DROP-DOWN LISTS (@Dataset <> 'MAIN'): report parameters whose available
      values come from the secured view, so they need the viewer's identity too
    ==========================================================================*/

    /*-- ATM / LIST_ONUS: dataset 'DataSet1' in Customer_ATM_Transactions_Detailed --*/
    IF @Report = 'ATM' AND @Dataset = 'LIST_ONUS'
    BEGIN
        SELECT DISTINCT
            CASE WHEN a.is_us_on_us = 1 THEN 'Yes'
                 WHEN a.is_others_on_us = 1 THEN 'Yes'
                 ELSE 'No' END                                 AS On_Us_Indicator
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'ATM'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- INTERNAL_TRANSFER / LIST_SUBTYPE: the transaction types of the report, from the RID (same scope
         as the report: Internal Transfer, client activity, sub type not BINT / LON / DEV) --*/
    IF @Report = 'INTERNAL_TRANSFER' AND @Dataset = 'LIST_SUBTYPE'
    BEGIN
        SELECT DISTINCT
            r.trx_subtype                                      AS Transaction_Type_Name
        FROM ref.trx_type_rid AS r
        WHERE r.trx_type_code = 'INTT'
          AND r.client_activity = 1
          AND r.trx_subtype_code NOT IN ('BINT', 'LON', 'DEV')
          AND r.trx_subtype IS NOT NULL
        ORDER BY Transaction_Type_Name;
        RETURN;
    END;

    /*-- INTERNAL_TRANSFER / LIST_MAINCLIENT_TYPE: same list as rep.usp_rpt_trx_summary --*/
    IF @Report = 'INTERNAL_TRANSFER' AND @Dataset = 'LIST_MAINCLIENT_TYPE'
    BEGIN
        SELECT Main_Client_Type
        FROM (SELECT DISTINCT Main_Client_Type = OBA_MAINCLIENT_TYPE FROM ref.DimMappClient
              WHERE ISNULL(OBA_MAINCLIENT_TYPE_CODE, '') <> '103'     -- no row shows a non-customer, and a
                AND OBA_MAINCLIENT_TYPE IS NOT NULL) AS x             -- customer always has a main type: not offered
        ORDER BY Main_Client_Type;
        RETURN;
    END;

    IF @Report = 'OUTGOING' AND @Dataset = 'LIST_DETAILED_TYPE'
    BEGIN
        SELECT DISTINCT
            ISNULL(a.trx_detailed_type, N'(Blank)')            AS Transaction_Detailedtype_Name
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.client_activity = 1
          AND a.client_initiated = 1
          AND a.trx_subtype_code = 'OUT'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        ORDER BY Transaction_Detailedtype_Name
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- OUTGOING / LIST_CHANNEL: 'Channel' drop-down of Outgoing Transactions Detailed               -- ADDED --*/
    IF @Report = 'OUTGOING' AND @Dataset = 'LIST_CHANNEL'
    BEGIN
        SELECT DISTINCT
            ISNULL(a.trx_channel, N'(Blank)')                  AS Transaction_Channel
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.client_activity = 1
          AND a.client_initiated = 1
          AND a.trx_subtype_code = 'OUT'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        ORDER BY Transaction_Channel
        OPTION (RECOMPILE);
        RETURN;
    END;

    IF @Report = 'INCOMING' AND @Dataset = 'LIST_DETAILED_TYPE'
    BEGIN
        SELECT DISTINCT
            ISNULL(a.trx_detailed_type, N'(Blank)')            AS Transaction_Detailedtype_Name
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.client_activity = '1'
          AND a.client_initiated = '1'
          AND a.trx_subtype_code = 'INC'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        ORDER BY Transaction_Detailedtype_Name
        OPTION (RECOMPILE);
        RETURN;
    END;

    IF @Report = 'BRANCH' AND @Dataset = 'LIST_BRANCH'
    BEGIN
        SELECT
            a.trx_branch_id                                    AS Branch_ID,
            MAX(a.trx_branch_name)                             AS Branch_Name,
            CONCAT(a.trx_branch_id, ' - ', MAX(a.trx_branch_name)) AS Branch_Label
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'BRANCH'
          AND a.client_activity = '1'
          and a.client_initiated='1'
          and a.trx_detailed_type_code<>'CPC'
          and (a.debit_customer_id <> '010557227' or a.credit_customer_id <> '010557227')
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
          AND a.trx_branch_id <> '001'      -- as in the report
        GROUP BY a.trx_branch_id
        ORDER BY a.trx_branch_id
        OPTION (RECOMPILE);
        RETURN;
    END;

    IF @Report = 'BRANCH' AND @Dataset = 'LIST_INPUT_USER'
    BEGIN
        SELECT DISTINCT
            a.input_user_name                                  AS Input_User_Name
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'BRANCH'
          AND a.client_activity = '1'
          and a.client_initiated='1'
          and a.trx_detailed_type_code<>'CPC'
          and (a.debit_customer_id <> '010557227' or a.credit_customer_id <> '010557227')
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
		  AND a.trx_branch_id IN (SELECT s.value FROM STRING_SPLIT(@Branches, '|') AS s)
          AND a.trx_branch_id <> '001'      -- as in the report
          
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- EBANKING / LIST_SUBTYPE: dataset 'Type' in Customer_E-Banking_Transactions_Detailed --*/
    IF @Report = 'EBANKING' AND @Dataset = 'LIST_SUBTYPE'
    BEGIN
        SELECT DISTINCT
            a.trx_subtype                                      AS Transaction_Type_Name
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'E-BANKING'
          AND a.client_activity = '1'
          and a.client_initiated= '1'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- SWIFT / LIST_DETAILED_TYPE: dataset 'DataSet1' in Customer_SWIFT_Transactions_Detailed --*/
    IF @Report = 'SWIFT' AND @Dataset = 'LIST_DETAILED_TYPE'
    BEGIN
        SELECT DISTINCT
            ISNULL(a.trx_detailed_type, N'(Blank)')            AS Transaction_Type_Name
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'SWIFT'
          AND a.client_activity = '1'
          and a.client_initiated= '1'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);
        RETURN;
    END;

END;

GO
--#END [rep].[usp_rpt_trx_detailed]

--#BEGIN [rep].[usp_rpt_trx_summary] | SQL_STORED_PROCEDURE | modified 2026-12-14 16:05:42 | chars 63480 | sha256 BDC42224E837AB8A65B07B94ECD419C2BB7C1AF4CF6C14B3C7D0BC28E5F31FB9
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


/* =====================================================================================
   rep.usp_rpt_trx_summary   (renamed from rep.usp_rpt_trx_analysis)
   -------------------------------------------------------------------------------------
   Report procedure for the summary reports (Transactions, Managers and branches, Customers).
   Reads rep.trx_summary_daily through rpt.vw_trx_summary_daily_Secured only, so it is fast and
   gives the same figures as the detailed reports:
     - same rows        the table is fed by rpt.vw_fact_daily_trx; @report applies the same scope
                        rules as the detailed report of the same name (rep.usp_rpt_trx_detailed)
     - same security    rpt.vw_trx_summary_daily_Secured = the rules of rpt.vw_fact_daily_trx_Secured
                        (row-level security for RPT_CTT; staff / private banking: name masked)
     - same measures    Transactions = entries, Volume = transaction amount ALL / EUR (each entry
                        rounded), Commission = commission ALL, Customers = distinct customer IDs
                        (not masked in the summaries - see Masking below)
     - same primary     the side of ref.trx_type_rid.primary_client; no primary_client = not counted
                        on the primary side (like the pcl_* columns of the view)
     - same client view TRX = as at the transaction; END = rep.usp_client_as_at on the last date of
                        the period chosen (the detailed report uses the same procedure)

   @dataset
     SUMMARY               one row per summary line (first x second x third level), current and
                           comparison period side by side, distinct customers per line, per
                           first-level group, per second-level group and in total
     TREND                 one row per first-level group x month or quarter
     PERIOD                the resolved current and comparison dates
     DEFAULTS              default year / month / quarter / month key / dates (last loaded book date)
     LIST_PERIOD_MONTH     months with data, newest first (MonthKey yyyymm, MonthLabel "October 2026")
     LIST_YEAR, LIST_MONTH, LIST_QUARTER, LIST_SUBTYPE, LIST_MAINCLIENT_TYPE   prompt lists
     LIST_TOP_N            "Top customers" prompt: Top 10 / 20 / 50 / 100, then All customers (value -1:
                           every customer on its own line, no "Other customers" line) when the first
                           level is CUSTOMER, otherwise one entry "All customers" (value 0). Any @top_n of
                           0 or below means every customer. The two "All customers" values differ so that
                           a report switching "Summary by" to Top customers does not keep the 0 of the
                           other options but starts again from its default (Top 10).

   @group1 / @group2 / @group3   the summary levels ('NONE' = no level). The reports send
                           "Summary by" as LEVEL1>LEVEL2[>LEVEL3], e.g. CRM_DEPARTMENT>CRM_SECTOR>CRM.

   @report (scope of the report family; NULL = no extra rule)
     INTERNAL_TRANSFER     the rules of the Customer Internal Transfer Detailed report:
                           status V, type INTT, client activity, sub type not BINT / LON / DEV,
                           primary customer main type not 103, no salary (SAL) to staff (1010)

   Period (@period_type): MONTH, QUARTER, YTD ("Year to selected date": 1 January to the end of
   the selected month), YEAR, R12 (12 months to the end of @month), CUSTOM (@date_from - @date_to);
   the reports offer MONTH, QUARTER and YTD. The current period stops at the last loaded book date
   and never after yesterday (D-1), so the current month runs to D-1; the comparison period
   (@compare = 'PY') is the same dates one year earlier. Amount bands: the band size is rounded to
   2 significant digits (exact on the table's amount buckets); every amount below 0 is one band "< 0".
   A main client type or portfolio list that holds every value is the same as no filter.

   Months and quarters come from the dates table ref.date.

   Masking: the summaries show the real customer ID. The name of staff (OBA sub type 1010) and private
   banking (1009) customers is shown as STAFF / PRIVATE BANKING (masked_name of the secured view); a
   customer masked on any entry read is masked on all of them, so the name never shows. Customers counts
   these customers one by one (the detailed reports mask the ID, so there each group is one customer ID).

   Changed 17-Nov-2026: third summary level, "< 0" amount band, LIST_TOP_N, current period to D-1 at
   most; the end-of-period client type and CRM / KAM is looked up only when the result uses it.
   Changed 18-Nov-2026: masking of the name only (the customer ID is shown), see Masking; the "Top customers"
   prompt also offers All customers after Top 100 (value -1, see LIST_TOP_N).
   Changed 19-Nov-2026: Internal Transfer, "as at the end of the period": a primary customer that is a non-customer
   (main type 103) or has no main type on the last day keeps its client type and CRM / KAM as at the transaction
   (the position that passed the report's rule), so no line shows a non-customer; LIST_MAINCLIENT_TYPE leaves the
   non-customer type out for Internal Transfer; portfolio names Branch CRM / BBD KAM/CRM / Blank (the keys BCRM /
   BKAM / OTHER do not change). Internal Transfer: "Not assigned" is not offered either (every offered main type
   selected = no filter, so the figures never change).
   ===================================================================================== */
CREATE   PROCEDURE [rep].[usp_rpt_trx_summary]
    @dataset              varchar(30),
    @period_type          varchar(10)    = 'YTD',
    @year                 int            = NULL,
    @month                int            = NULL,
    @quarter              int            = NULL,
    @month_key            int            = NULL,
    @date_from            date           = NULL,
    @date_to              date           = NULL,
    @compare              varchar(10)    = 'PY',
    @time_grain           varchar(10)    = 'MONTH',
    @group1               varchar(30)    = 'SUBTYPE',
    @group2               varchar(30)    = 'NONE',
    @group3               varchar(30)    = 'NONE',
    @trx_types            nvarchar(4000) = N'Internal Transfer',
    @family_subtypes      nvarchar(4000) = NULL,
    @subtypes             nvarchar(max)  = NULL,
    @main_client_types    nvarchar(4000) = NULL,
    @portfolio_types      nvarchar(4000) = NULL,
    @customer_id          nvarchar(50)   = NULL,
    @customer_name        nvarchar(200)  = NULL,
    @client_view          varchar(10)    = 'TRX',
    @side                 char(1)        = 'P',
    @trx_status           nvarchar(20)   = N'V',
    @exclude_own_accounts bit            = 0,
    @band_ccy             char(3)        = 'EUR',
    @band_size            decimal(19,2)  = NULL,
    @band_count           int            = 3,
    @top_n                int            = 0,
    @report               varchar(30)    = NULL,
    @ssrs_user_name       nvarchar(256)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    /* ---- 1. Clean the parameters -------------------------------------------------------- */
    SET @customer_id       = NULLIF(LTRIM(RTRIM(@customer_id)), N'');
    SET @customer_name     = NULLIF(LTRIM(RTRIM(@customer_name)), N'');
    SET @subtypes          = NULLIF(@subtypes, N'');
    SET @family_subtypes   = NULLIF(@family_subtypes, N'');
    SET @main_client_types = NULLIF(@main_client_types, N'');
    SET @portfolio_types   = NULLIF(@portfolio_types, N'');
    SET @trx_types         = ISNULL(NULLIF(@trx_types, N''), N'Internal Transfer');
    SET @compare           = ISNULL(@compare, 'NONE');
    SET @group1            = ISNULL(@group1, 'NONE');
    SET @group2            = ISNULL(@group2, 'NONE');
    SET @group3            = ISNULL(@group3, 'NONE');
    SET @client_view       = ISNULL(@client_view, 'TRX');
    IF @client_view = 'TODAY' SET @client_view = 'END';     -- earlier name of the same option
    IF @client_view <> 'END' SET @client_view = 'TRX';
    SET @side              = ISNULL(@side, 'P');
    SET @band_ccy          = ISNULL(@band_ccy, 'EUR');
    SET @top_n             = ISNULL(@top_n, 0);
    SET @exclude_own_accounts = ISNULL(@exclude_own_accounts, 0);
    SET @report            = NULLIF(LTRIM(RTRIM(@report)), '');
    IF @report IS NOT NULL AND @report NOT IN ('INTERNAL_TRANSFER')
        THROW 60070, 'rep.usp_rpt_trx_summary: unknown @report.', 1;
    IF @band_size IS NULL OR @band_size <= 0
        SET @band_size = IIF(@band_ccy = 'ALL', 2000000, 20000);
    BEGIN   -- band size to 2 significant digits (12,345 -> 12,000)
        DECLARE @unit decimal(19,2) = 1;
        WHILE @band_size >= @unit * 100 SET @unit = @unit * 10;
        SET @band_size = ROUND(@band_size / @unit, 0) * @unit;
        IF @band_size < 1 SET @band_size = 1;
    END;
    IF @band_count IS NOT NULL AND (@band_count < 1 OR @band_count > 100) SET @band_count = 3;
    IF @month_key / 100 BETWEEN 1900 AND 2999 AND @month_key % 100 BETWEEN 1 AND 12   -- one "month" prompt (yyyymm)
        SELECT @year = @month_key / 100, @month = @month_key % 100, @quarter = (@month_key % 100 - 1) / 3 + 1;
    -- A list with every value (the prompts send all values when nothing is excluded) is the same as no filter:
    -- every line's main client type is a ref.DimMappClient main type or 'Not assigned' (in the column's own
    -- type, as the filter below computes it), every portfolio BCRM, BKAM or OTHER. No filter = less work, same figures.
    -- Internal Transfer (primary customer): the prompt offers neither the non-customer type (103) nor "Not assigned";
    -- every type it offers = no filter, so a line without a main type (only possible with a client type that has a
    -- main type code but no name in ref.DimMappClient) still counts, as before.
    IF @main_client_types IS NOT NULL
       AND NOT EXISTS (SELECT ISNULL(d.OBA_MAINCLIENT_TYPE, N'Not assigned') FROM ref.DimMappClient AS d
                       WHERE NOT (ISNULL(@report, '') = 'INTERNAL_TRANSFER' AND @side = 'P'
                                  AND (ISNULL(d.OBA_MAINCLIENT_TYPE_CODE, '') = '103' OR d.OBA_MAINCLIENT_TYPE IS NULL))
                       UNION
                       SELECT N'Not assigned' WHERE NOT (ISNULL(@report, '') = 'INTERNAL_TRANSFER' AND @side = 'P')
                       UNION
                       SELECT ISNULL(MAX(d.OBA_MAINCLIENT_TYPE), N'Not assigned') FROM ref.DimMappClient AS d WHERE 1 = 0
                       HAVING NOT (ISNULL(@report, '') = 'INTERNAL_TRANSFER' AND @side = 'P')     -- (only gives the column's type)
                       EXCEPT
                       SELECT x.value FROM STRING_SPLIT(@main_client_types, N'|') AS x)
        SET @main_client_types = NULL;
    IF @portfolio_types IS NOT NULL
       AND NOT EXISTS (SELECT p.v FROM (VALUES (N'BCRM'), (N'BKAM'), (N'OTHER')) AS p (v)
                       EXCEPT
                       SELECT x.value FROM STRING_SPLIT(@portfolio_types, N'|') AS x)
        SET @portfolio_types = NULL;

    /* ---- 2. Period ------------------------------------------------------------------------ */
    DECLARE @data_to   date = (SELECT MAX(book_dt) FROM rep.trx_summary_daily);
    DECLARE @yesterday date = DATEADD(DAY, -1, CAST(GETDATE() AS date));
    DECLARE @ref_dt    date = CASE WHEN @data_to IS NULL OR @data_to > @yesterday THEN @yesterday ELSE @data_to END;   -- last loaded book date, D-1 at most

    IF @dataset = 'DEFAULTS'
    BEGIN
        SELECT DefYear     = YEAR(@ref_dt),
               DefMonth    = MONTH(@ref_dt),
               DefQuarter  = DATEPART(QUARTER, @ref_dt),
               DefMonthKey = YEAR(@ref_dt) * 100 + MONTH(@ref_dt),
               DefFrom    = CAST(DATEFROMPARTS(YEAR(@ref_dt), 1, 1) AS datetime),
               DefTo      = CAST(@ref_dt AS datetime);
        RETURN;
    END;

    SET @year    = ISNULL(@year, YEAR(@ref_dt));
    SET @month   = ISNULL(@month, MONTH(@ref_dt));
    SET @quarter = ISNULL(@quarter, DATEPART(QUARTER, @ref_dt));

    DECLARE @cur_from date, @cur_to date;
    IF @period_type = 'MONTH'
        SELECT @cur_from = DATEFROMPARTS(@year, @month, 1),
               @cur_to   = EOMONTH(DATEFROMPARTS(@year, @month, 1));
    ELSE IF @period_type = 'QUARTER'
        SELECT @cur_from = DATEFROMPARTS(@year, (@quarter - 1) * 3 + 1, 1),
               @cur_to   = EOMONTH(DATEFROMPARTS(@year, @quarter * 3, 1));
    ELSE IF @period_type = 'YEAR'
        SELECT @cur_from = DATEFROMPARTS(@year, 1, 1),
               @cur_to   = DATEFROMPARTS(@year, 12, 31);
    ELSE IF @period_type = 'R12'
        SELECT @cur_from = DATEADD(MONTH, -11, DATEFROMPARTS(@year, @month, 1)),
               @cur_to   = EOMONTH(DATEFROMPARTS(@year, @month, 1));
    ELSE IF @period_type = 'CUSTOM'
        SELECT @cur_from = ISNULL(@date_from, DATEFROMPARTS(YEAR(@ref_dt), MONTH(@ref_dt), 1)),
               @cur_to   = ISNULL(@date_to, @ref_dt);
    ELSE   -- YTD, "Year to selected date": January to the selected month (the current month: to D-1)
        SELECT @cur_from = DATEFROMPARTS(@year, 1, 1),
               @cur_to   = EOMONTH(DATEFROMPARTS(@year, @month, 1));

    IF @cur_to > @ref_dt SET @cur_to = @ref_dt;   -- stop at the last loaded book date, D-1 at most (like for like)

    DECLARE @cmp_from date = CASE WHEN @compare = 'PY' THEN DATEADD(YEAR, -1, @cur_from) END,
            @cmp_to   date = CASE WHEN @compare = 'PY' THEN DATEADD(YEAR, -1, @cur_to)   END;

    IF @dataset = 'PERIOD'
    BEGIN
        SELECT CurFrom = CAST(@cur_from AS datetime),
               CurTo   = CAST(@cur_to   AS datetime),
               CmpFrom = CAST(@cmp_from AS datetime),
               CmpTo   = CAST(@cmp_to   AS datetime),
               DataTo  = CAST(@data_to  AS datetime);
        RETURN;
    END;

    /* ---- 3. Prompt lists ------------------------------------------------------------------ */
    IF @dataset = 'LIST_TOP_N'      -- "Top customers": a choice only when the summary starts with the customers
    BEGIN
        SELECT TopN = v.TopN, TopNLabel = v.TopNLabel
        FROM (VALUES (10, N'Top 10', 1), (20, N'Top 20', 2), (50, N'Top 50', 3), (100, N'Top 100', 4),
                     (-1, N'All customers', 5),       -- Top customers: every customer
                     (0, N'All customers', 6)) AS v (TopN, TopNLabel, SortOrder)
        WHERE (@group1 = 'CUSTOMER' AND v.TopN <> 0)                  -- Top 10 ... Top 100, then All customers
           OR (ISNULL(@group1, 'NONE') <> 'CUSTOMER' AND v.TopN = 0)  -- other summaries: the prompt is not used
        ORDER BY v.SortOrder;
        RETURN;
    END;

    IF @dataset = 'LIST_YEAR'
    BEGIN
        DECLARE @min_y int = YEAR((SELECT MIN(book_dt) FROM rep.trx_summary_daily)),
                @max_y int = YEAR(@ref_dt);
        IF @min_y IS NULL OR @min_y > @max_y SET @min_y = @max_y;
        WITH y AS (SELECT YearId = @min_y UNION ALL SELECT YearId + 1 FROM y WHERE YearId < @max_y)
        SELECT YearId FROM y ORDER BY YearId DESC
        OPTION (MAXRECURSION 200);
        RETURN;
    END;

    IF @dataset = 'LIST_MONTH'
    BEGIN
        SELECT MonthId = CAST(MonthId AS int), MonthName = MAX(MonthName)
        FROM ref.date
        GROUP BY MonthId
        ORDER BY MonthId;
        RETURN;
    END;

    IF @dataset = 'LIST_QUARTER'
    BEGIN
        SELECT QuarterId = CAST(QuarterId AS int), QuarterName = MAX(QuarterName)
        FROM ref.date
        GROUP BY QuarterId
        ORDER BY QuarterId;
        RETURN;
    END;

    IF @dataset = 'LIST_PERIOD_MONTH'      -- months with data, newest first: 202610 / October 2026
    BEGIN
        DECLARE @first_m date = ISNULL((SELECT MIN(book_dt) FROM rep.trx_summary_daily), @ref_dt);
        SET @first_m = DATEFROMPARTS(YEAR(@first_m), MONTH(@first_m), 1);
        WITH m AS
        (
            SELECT first_day = @first_m
            UNION ALL
            SELECT DATEADD(MONTH, 1, first_day) FROM m WHERE first_day < DATEFROMPARTS(YEAR(@ref_dt), MONTH(@ref_dt), 1)
        )
        SELECT MonthKey   = YEAR(m.first_day) * 100 + MONTH(m.first_day),
               MonthLabel = ISNULL(MAX(d.MonthName), DATENAME(MONTH, m.first_day)) + N' ' + CAST(YEAR(m.first_day) AS nvarchar(4))
        FROM m
        LEFT JOIN ref.date AS d ON d.DateId = m.first_day
        GROUP BY m.first_day
        ORDER BY MonthKey DESC
        OPTION (MAXRECURSION 1200);
        RETURN;
    END;

    IF @dataset = 'LIST_MAINCLIENT_TYPE'   -- same list as rep.usp_rpt_trx_detailed
    BEGIN
        SELECT Main_Client_Type
        FROM (SELECT Main_Client_Type = ISNULL(OBA_MAINCLIENT_TYPE, N'Not assigned') FROM ref.DimMappClient
              -- Internal Transfer: no line shows a non-customer (main type 103) and a customer always has a main
              -- type, so neither the non-customer type nor "Not assigned" is offered
              WHERE NOT (ISNULL(@report, '') = 'INTERNAL_TRANSFER' AND @side = 'P'
                         AND (ISNULL(OBA_MAINCLIENT_TYPE_CODE, '') = '103' OR OBA_MAINCLIENT_TYPE IS NULL))
              UNION
              SELECT N'Not assigned' WHERE NOT (ISNULL(@report, '') = 'INTERNAL_TRANSFER' AND @side = 'P')) AS x
        ORDER BY Main_Client_Type;
        RETURN;
    END;

    IF @dataset = 'LIST_SUBTYPE'
    BEGIN
        CREATE TABLE #st (Transaction_Type_Name nvarchar(200) NOT NULL);

        INSERT INTO #st (Transaction_Type_Name)
        SELECT DISTINCT r.trx_subtype
        FROM ref.trx_type_rid AS r
        WHERE r.trx_subtype IS NOT NULL
          AND r.trx_type IN (SELECT value FROM STRING_SPLIT(@trx_types, N'|'))
          AND (@family_subtypes IS NULL OR r.trx_subtype IN (SELECT value FROM STRING_SPLIT(@family_subtypes, N'|')))
          AND (@report IS NULL
               OR (@report = 'INTERNAL_TRANSFER'
                   AND r.trx_type_code = 'INTT'
                   AND r.client_activity = 1
                   AND r.trx_subtype_code NOT IN ('BINT', 'LON', 'DEV')))
          AND EXISTS (SELECT 1
                      FROM rep.trx_summary_daily AS s
                      WHERE s.trx_type_id = r.id
                        AND (s.book_dt BETWEEN @cur_from AND @cur_to OR s.book_dt BETWEEN @cmp_from AND @cmp_to));

        IF NOT EXISTS (SELECT 1 FROM #st)              -- no data in the period: offer the whole family
            INSERT INTO #st (Transaction_Type_Name)
            SELECT DISTINCT r.trx_subtype
            FROM ref.trx_type_rid AS r
            WHERE r.trx_subtype IS NOT NULL
              AND r.trx_type IN (SELECT value FROM STRING_SPLIT(@trx_types, N'|'))
              AND (@family_subtypes IS NULL OR r.trx_subtype IN (SELECT value FROM STRING_SPLIT(@family_subtypes, N'|')))
              AND (@report IS NULL
                   OR (@report = 'INTERNAL_TRANSFER'
                       AND r.trx_type_code = 'INTT'
                       AND r.client_activity = 1
                       AND r.trx_subtype_code NOT IN ('BINT', 'LON', 'DEV')));

        SELECT Transaction_Type_Name FROM #st ORDER BY Transaction_Type_Name;
        RETURN;
    END;

    IF @dataset NOT IN ('SUMMARY', 'TREND')
    BEGIN
        RAISERROR('rep.usp_rpt_trx_summary: unknown @dataset %s', 16, 1, @dataset);
        RETURN;
    END;

    IF @dataset = 'TREND' AND ISNULL(@time_grain, 'NONE') NOT IN ('MONTH', 'QUARTER')
    BEGIN   -- no trend asked: same columns, no rows, no work
        SELECT G1Key = CAST(NULL AS nvarchar(400)), G1Label = CAST(NULL AS nvarchar(400)), SortKey1 = CAST(NULL AS int),
               BucketKey = CAST(NULL AS int), BucketLabel = CAST(NULL AS nvarchar(50)),
               Trx_C = CAST(NULL AS int), Trx_P = CAST(NULL AS int),
               VolALL_C = CAST(NULL AS decimal(19,2)), VolALL_P = CAST(NULL AS decimal(19,2)),
               VolEUR_C = CAST(NULL AS decimal(19,2)), VolEUR_P = CAST(NULL AS decimal(19,2)),
               Comm_C = CAST(NULL AS decimal(19,2)), Comm_P = CAST(NULL AS decimal(19,2)),
               Cust_C = CAST(NULL AS int), Cust_P = CAST(NULL AS int),
               BCust_C = CAST(NULL AS int), BCust_P = CAST(NULL AS int),
               G1Cust_C = CAST(NULL AS int), G1Cust_P = CAST(NULL AS int),
               TCust_C = CAST(NULL AS int), TCust_P = CAST(NULL AS int)
        WHERE 1 = 0;
        RETURN;
    END;

    /* ---- 4. Viewer identity for the row-level security (one audit row per report run) ----- */
    DECLARE @write_log bit = CASE WHEN @dataset = 'SUMMARY' THEN 1 ELSE 0 END;

    EXEC sec.usp_begin_report_session @report_code    = 'RPT_CTT',
                                      @ssrs_user_name = @ssrs_user_name,
                                      @write_log      = @write_log;

    /* ---- 5. Lookups ----------------------------------------------------------------------- */
    -- Client types, one row per id
    SELECT id                       = d.id,
           OBA_MAINCLIENT_TYPE      = MAX(d.OBA_MAINCLIENT_TYPE),
           OBA_MAINCLIENT_TYPE_CODE = MAX(d.OBA_MAINCLIENT_TYPE_CODE),
           OBA_CLIENT_TYPE          = MAX(d.OBA_CLIENT_TYPE),
           OBA_SUBCLIENT_TYPE       = MAX(d.OBA_SUBCLIENT_TYPE),
           OBA_SUBCLIENT_TYPE_CODE  = MAX(d.OBA_SUBCLIENT_TYPE_CODE)
    INTO #dmc
    FROM ref.DimMappClient AS d
    GROUP BY d.id;

    -- Branch and region names (latest version of each branch)
    SELECT branch_code = CAST(x.branch_code AS nvarchar(50)), branch_name = LEFT(x.branch_name, 200)
    INTO #br
    FROM (SELECT branch_code, branch_name,
                 rn = ROW_NUMBER() OVER (PARTITION BY branch_code ORDER BY effective_to DESC)
          FROM ref.branches) AS x
    WHERE x.rn = 1;

    SELECT region_code = CAST(region_code AS nvarchar(50)), region_name = LEFT(MAX(region_name), 200)
    INTO #rg
    FROM ref.branches
    WHERE region_code IS NOT NULL
    GROUP BY region_code;

    DECLARE @need_ccy        bit = IIF('CURRENCY'         IN (@group1, @group2, @group3), 1, 0),
            @need_band       bit = IIF('BAND'             IN (@group1, @group2, @group3), 1, 0),
            @need_inp        bit = IIF('INPUT_USER'       IN (@group1, @group2, @group3), 1, 0),
            @need_inp_sector bit = IIF('INPUT_SECTOR'     IN (@group1, @group2, @group3), 1, 0),
            @need_inp_dept   bit = IIF('INPUT_DEPARTMENT' IN (@group1, @group2, @group3), 1, 0),
            @need_region     bit = IIF('TRX_REGION'       IN (@group1, @group2, @group3), 1, 0),
            @need_tbranch    bit = IIF('TRX_BRANCH'       IN (@group1, @group2, @group3), 1, 0),
            @need_abranch    bit = IIF('ACC_BRANCH'       IN (@group1, @group2, @group3), 1, 0),
            -- a level that shows client type, portfolio or CRM / KAM (as at the transaction or the end of the period)
            @need_client     bit = IIF(@group1 IN ('MAIN_CLIENT_TYPE', 'CLIENT_TYPE', 'CLIENT_SUBTYPE', 'PORTFOLIO', 'CRM', 'CRM_SECTOR', 'CRM_DEPARTMENT')
                                    OR @group2 IN ('MAIN_CLIENT_TYPE', 'CLIENT_TYPE', 'CLIENT_SUBTYPE', 'PORTFOLIO', 'CRM', 'CRM_SECTOR', 'CRM_DEPARTMENT')
                                    OR @group3 IN ('MAIN_CLIENT_TYPE', 'CLIENT_TYPE', 'CLIENT_SUBTYPE', 'PORTFOLIO', 'CRM', 'CRM_SECTOR', 'CRM_DEPARTMENT'), 1, 0);

    /* ---- 6. Rows of the current and comparison period (secured, in scope) ------------------ */
    CREATE TABLE #s
    (
        per                char(1)        NOT NULL,     -- C = current period, P = comparison period
        bucket_key         int            NOT NULL,     -- month (yyyymm) or quarter (yyyyq) on the current-period calendar
        customer_key       bigint         NULL,
        customer_id        nvarchar(50)   NULL,         -- real customer ID (not masked in the summaries)
        is_masked          bit            NOT NULL,     -- staff / private banking customer at this entry
        masked_name        nvarchar(50)   NULL,         -- STAFF / PRIVATE BANKING: shown instead of the name
        trx_type_id        varchar(50)    NULL,
        client_id_type     varchar(50)    NULL,         -- as at the transaction
        crm_user_code      nvarchar(50)   NULL,
        crm_user_name      nvarchar(400)  NULL,
        crm_portfolio_type nvarchar(100)  NULL,
        crm_sector         nvarchar(400)  NULL,
        crm_department     nvarchar(400)  NULL,
        acc_ccy            varchar(10)    NULL,
        band_bucket        decimal(19,2)  NULL,
        input_user_id      nvarchar(50)   NULL,
        input_user_name    nvarchar(400)  NULL,
        input_sector       nvarchar(400)  NULL,
        input_department   nvarchar(400)  NULL,
        trx_region_code    nvarchar(50)   NULL,
        trx_branch_code    nvarchar(50)   NULL,
        acc_branch_code    nvarchar(50)   NULL,
        trx_cnt            int            NOT NULL,
        amount             decimal(19,2)  NULL,
        vol_all            decimal(19,2)  NULL,
        vol_eur            decimal(19,2)  NULL,
        commission_all     decimal(19,2)  NULL,
        max_eur            decimal(19,2)  NULL
    );

    INSERT INTO #s
    (
        per, bucket_key, customer_key, customer_id, is_masked, masked_name, trx_type_id, client_id_type,
        crm_user_code, crm_user_name, crm_portfolio_type, crm_sector, crm_department,
        acc_ccy, band_bucket, input_user_id, input_user_name, input_sector, input_department,
        trx_region_code, trx_branch_code, acc_branch_code,
        trx_cnt, amount, vol_all, vol_eur, commission_all, max_eur
    )
    SELECT
        p.per, tk.bucket_key, s.customer_key, s.customer_id, s.is_masked, s.masked_name, s.trx_type_id, s.client_id_type,
        s.crm_user_code, s.crm_user_name, s.crm_portfolio_type, s.crm_sector, s.crm_department,
        g.acc_ccy, g.band_bucket, g.input_user_id, g.input_user_name, g.input_sector, g.input_department,
        g.trx_region_code, g.trx_branch_code, g.acc_branch_code,
        trx_cnt        = SUM(s.trx_cnt),
        amount         = SUM(s.amount),
        vol_all        = SUM(s.trx_amount_all),
        vol_eur        = SUM(s.trx_amount_eur),
        commission_all = SUM(s.commission_all),
        max_eur        = MAX(s.max_trx_amount_eur)
    FROM rpt.vw_trx_summary_daily_Secured AS s
    JOIN ref.trx_type_rid AS r ON r.id = s.trx_type_id
    -- primary customer's and credit customer's client type, as at the transaction (scope rules)
    LEFT JOIN #dmc AS pm ON pm.id = CASE r.primary_client
                                        WHEN 'C' THEN IIF(s.cust_role = 'C', s.client_id_type, s.cpty_client_id_type)
                                        WHEN 'D' THEN IIF(s.cust_role = 'D', s.client_id_type, s.cpty_client_id_type)
                                    END
    LEFT JOIN #dmc AS cm ON cm.id = IIF(s.cust_role = 'C', s.client_id_type, s.cpty_client_id_type)
    LEFT JOIN rep.dim_customer AS tn ON @customer_name IS NOT NULL AND tn.customer_key = s.customer_key
    CROSS APPLY (SELECT per = CASE WHEN s.book_dt BETWEEN @cur_from AND @cur_to THEN 'C' ELSE 'P' END) AS p
    CROSS APPLY (SELECT dt = IIF(p.per = 'P', DATEADD(YEAR, 1, s.book_dt), s.book_dt)) AS td
    CROSS APPLY (SELECT bucket_key = CASE WHEN @dataset <> 'TREND' THEN 0
                                          WHEN @time_grain = 'MONTH'   THEN YEAR(td.dt) * 100 + MONTH(td.dt)
                                          WHEN @time_grain = 'QUARTER' THEN YEAR(td.dt) * 10 + DATEPART(QUARTER, td.dt)
                                          ELSE 0 END) AS tk
    CROSS APPLY (SELECT acc_ccy          = IIF(@need_ccy = 1, s.acc_ccy, NULL),
                        band_bucket      = IIF(@need_band = 1, IIF(@band_ccy = 'ALL', s.amt_bucket_all, s.amt_bucket_eur), NULL),
                        input_user_id    = IIF(@need_inp = 1, s.input_user_id, NULL),
                        input_user_name  = IIF(@need_inp = 1, s.input_user_name, NULL),
                        input_sector     = IIF(@need_inp_sector = 1, s.input_sector, NULL),
                        input_department = IIF(@need_inp_dept = 1, s.input_department, NULL),
                        trx_region_code  = IIF(@need_region = 1, s.trx_region_code, NULL),
                        trx_branch_code  = IIF(@need_tbranch = 1, s.trx_branch_code, NULL),
                        acc_branch_code  = IIF(@need_abranch = 1, s.acc_branch_code, NULL)) AS g
    WHERE (s.book_dt BETWEEN @cur_from AND @cur_to OR s.book_dt BETWEEN @cmp_from AND @cmp_to)
      AND ((@side = 'P' AND s.cust_role = r.primary_client) OR (@side IN ('D', 'C') AND s.cust_role = @side))
      AND r.trx_type IN (SELECT value FROM STRING_SPLIT(@trx_types, N'|'))
      AND (@family_subtypes IS NULL OR r.trx_subtype IN (SELECT value FROM STRING_SPLIT(@family_subtypes, N'|')))
      AND (@subtypes        IS NULL OR r.trx_subtype IN (SELECT value FROM STRING_SPLIT(@subtypes, N'|')))
      AND (@trx_status      IS NULL OR s.trx_status = @trx_status)
      AND (@exclude_own_accounts = 0 OR ISNULL(s.is_same_cust, 0) = 0)
      AND (@customer_id     IS NULL OR LTRIM(RTRIM(s.customer_id)) = @customer_id)
      AND (@customer_name   IS NULL OR IIF(s.is_masked = 1, s.masked_name, tn.customer_name) LIKE N'%' + @customer_name + N'%')
      -- scope: the same rules, with the same NULL behaviour, as the detailed report of @report
      AND (@report IS NULL
           OR (@report = 'INTERNAL_TRANSFER'
               AND r.trx_type_code = 'INTT'
               AND r.client_activity = 1
               AND r.trx_subtype_code NOT IN ('BINT', 'LON', 'DEV')
               AND pm.OBA_MAINCLIENT_TYPE_CODE <> '103'
               AND NOT (r.trx_detailed_type_code = 'SAL' AND cm.OBA_SUBCLIENT_TYPE_CODE = '1010')))
    GROUP BY
        p.per, tk.bucket_key, s.customer_key, s.customer_id, s.is_masked, s.masked_name, s.trx_type_id, s.client_id_type,
        s.crm_user_code, s.crm_user_name, s.crm_portfolio_type, s.crm_sector, s.crm_department,
        g.acc_ccy, g.band_bucket, g.input_user_id, g.input_user_name, g.input_sector, g.input_department,
        g.trx_region_code, g.trx_branch_code, g.acc_branch_code
    OPTION (RECOMPILE);

    /* ---- 7. Client type and CRM / KAM as at the end of the period (and customer names) ---- */
    CREATE TABLE #client_as_at
    (
        customer_key        bigint         NOT NULL PRIMARY KEY,
        customer_name       nvarchar(400)  NULL,
        client_id_type      varchar(50)    NULL,
        crm_code            nvarchar(50)   NULL,
        crm_name            nvarchar(400)  NULL,
        crm_portfolio       nvarchar(100)  NULL,
        crm_sector_code     nvarchar(100)  NULL,
        crm_sector          nvarchar(400)  NULL,
        crm_department_code nvarchar(100)  NULL,
        crm_department      nvarchar(400)  NULL
    );

    IF 'CUSTOMER' IN (@group1, @group2, @group3)
       OR (@client_view = 'END' AND (@need_client = 1 OR @main_client_types IS NOT NULL OR @portfolio_types IS NOT NULL))
    BEGIN
        INSERT INTO #client_as_at (customer_key)
        SELECT DISTINCT customer_key FROM #s WHERE customer_key IS NOT NULL;

        EXEC rep.usp_client_as_at @as_at = @cur_to;
    END;

    /* ---- 8. Summary lines per period ------------------------------------------------------ */
    CREATE TABLE #b
    (
        per                char(1)        NOT NULL,
        bucket_key         int            NULL,
        customer_id        nvarchar(50)   NULL,
        customer_name      nvarchar(400)  NULL,
        d_subtype          nvarchar(200)  NULL,
        d_detailed         nvarchar(200)  NULL,
        d_channel          nvarchar(100)  NULL,
        d_initiated        nvarchar(50)   NULL,
        d_ccy              nvarchar(10)   NULL,
        d_band             int            NULL,
        d_main_type        nvarchar(200)  NULL,
        d_client_type      nvarchar(200)  NULL,
        d_client_sub       nvarchar(200)  NULL,
        d_portfolio        nvarchar(20)   NULL,
        d_crm_code         nvarchar(50)   NULL,
        d_crm_name         nvarchar(200)  NULL,
        d_crm_sector       nvarchar(200)  NULL,
        d_crm_dept         nvarchar(200)  NULL,
        d_inp_user         nvarchar(50)   NULL,
        d_inp_name         nvarchar(200)  NULL,
        d_inp_sector       nvarchar(200)  NULL,
        d_inp_dept         nvarchar(200)  NULL,
        d_trx_region       nvarchar(50)   NULL,
        d_trx_region_name  nvarchar(200)  NULL,
        d_trx_branch       nvarchar(50)   NULL,
        d_trx_branch_name  nvarchar(200)  NULL,
        d_acc_branch       nvarchar(50)   NULL,
        d_acc_branch_name  nvarchar(200)  NULL,
        d_activity         int            NULL,
        trx_cnt            int            NOT NULL,
        amount             decimal(19,2)  NULL,
        amount_all         decimal(19,2)  NULL,
        amount_eur         decimal(19,2)  NULL,
        commission_all     decimal(19,2)  NULL,
        max_amount_eur     decimal(19,2)  NULL
    );

    INSERT INTO #b
    (
        per, bucket_key, customer_id, customer_name,
        d_subtype, d_detailed, d_channel, d_initiated, d_ccy, d_band,
        d_main_type, d_client_type, d_client_sub, d_portfolio,
        d_crm_code, d_crm_name, d_crm_sector, d_crm_dept,
        d_inp_user, d_inp_name, d_inp_sector, d_inp_dept,
        d_trx_region, d_trx_region_name, d_trx_branch, d_trx_branch_name, d_acc_branch, d_acc_branch_name,
        d_activity,
        trx_cnt, amount, amount_all, amount_eur, commission_all, max_amount_eur
    )
    SELECT
        s.per, s.bucket_key, s.customer_id, nm.customer_name,
        d.d_subtype, d.d_detailed, d.d_channel, d.d_initiated, d.d_ccy, d.d_band,
        d.d_main_type, d.d_client_type, d.d_client_sub, d.d_portfolio,
        d.d_crm_code, d.d_crm_name, d.d_crm_sector, d.d_crm_dept,
        d.d_inp_user, d.d_inp_name, d.d_inp_sector, d.d_inp_dept,
        d.d_trx_region, d.d_trx_region_name, d.d_trx_branch, d.d_trx_branch_name, d.d_acc_branch, d.d_acc_branch_name,
        d_activity     = NULL,
        trx_cnt        = SUM(s.trx_cnt),
        amount         = SUM(s.amount),
        amount_all     = SUM(s.vol_all),
        amount_eur     = SUM(s.vol_eur),
        commission_all = SUM(s.commission_all),
        max_amount_eur = MAX(s.max_eur)
    FROM #s AS s
    JOIN ref.trx_type_rid       AS r  ON r.id = s.trx_type_id
    LEFT JOIN #client_as_at     AS cc ON cc.customer_key = s.customer_key
    LEFT JOIN #dmc              AS e  ON e.id = cc.client_id_type          -- client type on the last day of the period
    -- "As at the end of the period": the primary customer of an Internal Transfer takes its end-of-period client type
    -- and CRM / KAM only if it is still a customer then (a main type, not 103 = non-customer); otherwise it keeps its
    -- position at the transaction - the one that passed the report's rule (main type known, not 103).
    -- #s holds the rows of @side only: with 'P' (the reports) every line is the primary customer's.
    CROSS APPLY (SELECT use_end = CASE WHEN @client_view <> 'END' THEN 0
                                       WHEN @report = 'INTERNAL_TRANSFER' AND (@side = 'P' OR @side = r.primary_client)
                                            AND NOT (ISNULL(e.OBA_MAINCLIENT_TYPE_CODE, '103') <> '103'
                                                     AND e.OBA_MAINCLIENT_TYPE IS NOT NULL) THEN 0
                                       ELSE 1 END) AS ue
    LEFT JOIN #dmc              AS m  ON m.id = IIF(ue.use_end = 1, cc.client_id_type, s.client_id_type)
    LEFT JOIN #br               AS tb ON tb.branch_code = s.trx_branch_code
    LEFT JOIN #br               AS ab ON ab.branch_code = s.acc_branch_code
    LEFT JOIN #rg               AS rg ON rg.region_code = s.trx_region_code
    CROSS APPLY (SELECT customer_name = IIF(s.is_masked = 1, s.masked_name, cc.customer_name)) AS nm
    CROSS APPLY (SELECT main_type  = ISNULL(m.OBA_MAINCLIENT_TYPE, N'Not assigned'),
                        portfolio  = CASE WHEN IIF(ue.use_end = 1, cc.crm_portfolio, s.crm_portfolio_type) IN (N'BCRM', N'BKAM')
                                          THEN IIF(ue.use_end = 1, cc.crm_portfolio, s.crm_portfolio_type) ELSE N'OTHER' END,
                        crm_code   = IIF(ue.use_end = 1, cc.crm_code,       s.crm_user_code),
                        crm_name   = IIF(ue.use_end = 1, cc.crm_name,       s.crm_user_name),
                        crm_sector = IIF(ue.use_end = 1, cc.crm_sector,     s.crm_sector),
                        crm_dept   = IIF(ue.use_end = 1, cc.crm_department, s.crm_department)) AS v
    CROSS APPLY (SELECT
        d_subtype         = CASE WHEN 'SUBTYPE'          IN (@group1, @group2, @group3) THEN LEFT(r.trx_subtype, 200) END,
        d_detailed        = CASE WHEN 'DETAILED'         IN (@group1, @group2, @group3) THEN LEFT(r.trx_detailed_type, 200) END,
        d_channel         = CASE WHEN 'CHANNEL'          IN (@group1, @group2, @group3) THEN LEFT(r.channel, 100) END,
        d_initiated       = CASE WHEN 'INITIATED'        IN (@group1, @group2, @group3)
                                 THEN CASE WHEN r.client_initiated = 1 THEN N'Customer' ELSE N'Bank / automatic' END END,
        d_ccy             = CASE WHEN 'CURRENCY'         IN (@group1, @group2, @group3) THEN s.acc_ccy END,
        d_band            = CASE WHEN 'BAND'             IN (@group1, @group2, @group3)
                                 THEN CASE WHEN s.band_bucket IS NULL THEN NULL
                                           WHEN s.band_bucket < 0 THEN -1                     -- every amount below 0: band "< 0"
                                           WHEN @band_count IS NOT NULL AND s.band_bucket >= @band_size * @band_count THEN @band_count
                                           ELSE CAST(FLOOR(s.band_bucket / @band_size) AS int) END END,
        d_main_type       = CASE WHEN 'MAIN_CLIENT_TYPE' IN (@group1, @group2, @group3) THEN LEFT(v.main_type, 200) END,
        d_client_type     = CASE WHEN 'CLIENT_TYPE'      IN (@group1, @group2, @group3) THEN LEFT(m.OBA_CLIENT_TYPE, 200) END,
        d_client_sub      = CASE WHEN 'CLIENT_SUBTYPE'   IN (@group1, @group2, @group3) THEN LEFT(m.OBA_SUBCLIENT_TYPE, 200) END,
        d_portfolio       = CASE WHEN 'PORTFOLIO'        IN (@group1, @group2, @group3) THEN v.portfolio END,
        d_crm_code        = CASE WHEN 'CRM'              IN (@group1, @group2, @group3) THEN v.crm_code END,
        d_crm_name        = CASE WHEN 'CRM'              IN (@group1, @group2, @group3) THEN LEFT(v.crm_name, 200) END,
        d_crm_sector      = CASE WHEN 'CRM_SECTOR'       IN (@group1, @group2, @group3) THEN LEFT(v.crm_sector, 200) END,
        d_crm_dept        = CASE WHEN 'CRM_DEPARTMENT'   IN (@group1, @group2, @group3) THEN LEFT(v.crm_dept, 200) END,
        d_inp_user        = CASE WHEN 'INPUT_USER'       IN (@group1, @group2, @group3) THEN s.input_user_id END,
        d_inp_name        = CASE WHEN 'INPUT_USER'       IN (@group1, @group2, @group3) THEN LEFT(s.input_user_name, 200) END,
        d_inp_sector      = CASE WHEN 'INPUT_SECTOR'     IN (@group1, @group2, @group3) THEN LEFT(s.input_sector, 200) END,
        d_inp_dept        = CASE WHEN 'INPUT_DEPARTMENT' IN (@group1, @group2, @group3) THEN LEFT(s.input_department, 200) END,
        d_trx_region      = CASE WHEN 'TRX_REGION'       IN (@group1, @group2, @group3) THEN s.trx_region_code END,
        d_trx_region_name = CASE WHEN 'TRX_REGION'       IN (@group1, @group2, @group3) THEN LEFT(rg.region_name, 200) END,
        d_trx_branch      = CASE WHEN 'TRX_BRANCH'       IN (@group1, @group2, @group3) THEN s.trx_branch_code END,
        d_trx_branch_name = CASE WHEN 'TRX_BRANCH'       IN (@group1, @group2, @group3) THEN LEFT(tb.branch_name, 200) END,
        d_acc_branch      = CASE WHEN 'ACC_BRANCH'       IN (@group1, @group2, @group3) THEN s.acc_branch_code END,
        d_acc_branch_name = CASE WHEN 'ACC_BRANCH'       IN (@group1, @group2, @group3) THEN LEFT(ab.branch_name, 200) END
    ) AS d
    WHERE (@main_client_types IS NULL OR v.main_type IN (SELECT value FROM STRING_SPLIT(@main_client_types, N'|')))
      AND (@portfolio_types   IS NULL OR v.portfolio IN (SELECT value FROM STRING_SPLIT(@portfolio_types, N'|')))
    GROUP BY
        s.per, s.bucket_key, s.customer_id, nm.customer_name,
        d.d_subtype, d.d_detailed, d.d_channel, d.d_initiated, d.d_ccy, d.d_band,
        d.d_main_type, d.d_client_type, d.d_client_sub, d.d_portfolio,
        d.d_crm_code, d.d_crm_name, d.d_crm_sector, d.d_crm_dept,
        d.d_inp_user, d.d_inp_name, d.d_inp_sector, d.d_inp_dept,
        d.d_trx_region, d.d_trx_region_name, d.d_trx_branch, d.d_trx_branch_name, d.d_acc_branch, d.d_acc_branch_name
    OPTION (RECOMPILE);

    -- a customer masked on any entry read (staff / private banking at that transaction) is masked on all of them:
    -- the name never shows next to the customer ID
    IF 'CUSTOMER' IN (@group1, @group2, @group3)
        UPDATE b
        SET    customer_name = m.masked_name
        FROM   #b AS b
        JOIN  (SELECT customer_id, masked_name = MAX(masked_name)
               FROM   #s
               WHERE  is_masked = 1 AND customer_id IS NOT NULL
               GROUP BY customer_id) AS m
          ON   m.customer_id = b.customer_id;

    /* ---- 9. Customers by number of transactions in the period (ACTIVITY_BAND) ----------- */
    IF 'ACTIVITY_BAND' IN (@group1, @group2, @group3)
    BEGIN
        WITH n AS (SELECT per, customer_id, cnt = SUM(trx_cnt) FROM #b WHERE customer_id IS NOT NULL GROUP BY per, customer_id)
        UPDATE b
        SET d_activity = CASE WHEN n.cnt <= 1 THEN 1 WHEN n.cnt <= 5 THEN 2 WHEN n.cnt <= 20 THEN 3
                              WHEN n.cnt <= 100 THEN 4 ELSE 5 END
        FROM #b AS b
        JOIN n ON n.per = b.per AND n.customer_id = b.customer_id;
    END;

    /* ---- 10. Top N customers (first level = CUSTOMER), ranked on the current period ------- */
    CREATE TABLE #top (customer_id nvarchar(50) NOT NULL PRIMARY KEY, rn int NOT NULL);
    IF @group1 = 'CUSTOMER' AND @top_n > 0
        INSERT INTO #top (customer_id, rn)
        SELECT customer_id, ROW_NUMBER() OVER (ORDER BY SUM(IIF(per = 'C', amount_all, 0)) DESC, customer_id)
        FROM #b
        WHERE customer_id IS NOT NULL
        GROUP BY customer_id;

    /* ---- 11. Summary lines ----------------------------------------------------------------- */
    SELECT
        b.per, b.bucket_key, b.customer_id,
        b.trx_cnt, b.amount, b.amount_all, b.amount_eur, b.commission_all, b.max_amount_eur,
        g1key   = IIF(@group1 = 'NONE', N'~ALL', ISNULL(CASE @group1
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'BAND' THEN CAST(b.d_band AS nvarchar(20))
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN b.d_portfolio
                    WHEN 'CRM' THEN b.d_crm_code
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN b.d_inp_user
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN b.d_trx_region
                    WHEN 'TRX_BRANCH' THEN b.d_trx_branch
                    WHEN 'ACC_BRANCH' THEN b.d_acc_branch
                    WHEN 'CUSTOMER' THEN CASE WHEN b.customer_id IS NULL THEN NULL WHEN @top_n > 0 AND ISNULL(t.rn, 2147483647) > @top_n THEN N'~OTHER' ELSE b.customer_id END
                    WHEN 'ACTIVITY_BAND' THEN CAST(b.d_activity AS nvarchar(20))
                END, N'~NA')),
        g1label = IIF(@group1 = 'NONE', N'Total', CASE @group1
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'BAND' THEN NULL
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN N'Branch CRM' WHEN N'BKAM' THEN N'BBD KAM/CRM' ELSE N'Blank' END
                    WHEN 'CRM' THEN IIF(b.d_crm_code IS NULL, NULL, CONCAT(b.d_crm_code, IIF(b.d_crm_name IS NULL, N'', N' - ' + b.d_crm_name)))
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN IIF(b.d_inp_user IS NULL, NULL, CONCAT(b.d_inp_user, IIF(b.d_inp_name IS NULL, N'', N' - ' + b.d_inp_name)))
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN ISNULL(b.d_trx_region_name, b.d_trx_region)
                    WHEN 'TRX_BRANCH' THEN IIF(b.d_trx_branch IS NULL, NULL, CONCAT(b.d_trx_branch, IIF(b.d_trx_branch_name IS NULL, N'', N' - ' + b.d_trx_branch_name)))
                    WHEN 'ACC_BRANCH' THEN IIF(b.d_acc_branch IS NULL, NULL, CONCAT(b.d_acc_branch, IIF(b.d_acc_branch_name IS NULL, N'', N' - ' + b.d_acc_branch_name)))
                    WHEN 'CUSTOMER' THEN CASE WHEN b.customer_id IS NULL THEN NULL WHEN @top_n > 0 AND ISNULL(t.rn, 2147483647) > @top_n THEN N'Other customers' ELSE CONCAT(b.customer_id, IIF(b.customer_name IS NULL, N'', N' - ' + b.customer_name)) END
                    WHEN 'ACTIVITY_BAND' THEN CASE b.d_activity WHEN 1 THEN N'1 transaction' WHEN 2 THEN N'2 - 5 transactions' WHEN 3 THEN N'6 - 20 transactions' WHEN 4 THEN N'21 - 100 transactions' WHEN 5 THEN N'Over 100 transactions' END
                END),
        g1sort  = IIF(@group1 = 'NONE', 0, CASE @group1
                    WHEN 'BAND' THEN b.d_band
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN 1 WHEN N'BKAM' THEN 2 ELSE 3 END
                    WHEN 'CUSTOMER' THEN IIF(@top_n > 0 AND b.customer_id IS NOT NULL AND ISNULL(t.rn, 2147483647) > @top_n, 1, 0)
                    WHEN 'ACTIVITY_BAND' THEN b.d_activity
                    ELSE 0
                END),
        g2key   = IIF(@group2 = 'NONE', N'~ALL', ISNULL(CASE @group2
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'BAND' THEN CAST(b.d_band AS nvarchar(20))
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN b.d_portfolio
                    WHEN 'CRM' THEN b.d_crm_code
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN b.d_inp_user
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN b.d_trx_region
                    WHEN 'TRX_BRANCH' THEN b.d_trx_branch
                    WHEN 'ACC_BRANCH' THEN b.d_acc_branch
                    WHEN 'CUSTOMER' THEN b.customer_id
                    WHEN 'ACTIVITY_BAND' THEN CAST(b.d_activity AS nvarchar(20))
                END, N'~NA')),
        g2label = CASE @group2
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'BAND' THEN NULL
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN N'Branch CRM' WHEN N'BKAM' THEN N'BBD KAM/CRM' ELSE N'Blank' END
                    WHEN 'CRM' THEN IIF(b.d_crm_code IS NULL, NULL, CONCAT(b.d_crm_code, IIF(b.d_crm_name IS NULL, N'', N' - ' + b.d_crm_name)))
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN IIF(b.d_inp_user IS NULL, NULL, CONCAT(b.d_inp_user, IIF(b.d_inp_name IS NULL, N'', N' - ' + b.d_inp_name)))
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN ISNULL(b.d_trx_region_name, b.d_trx_region)
                    WHEN 'TRX_BRANCH' THEN IIF(b.d_trx_branch IS NULL, NULL, CONCAT(b.d_trx_branch, IIF(b.d_trx_branch_name IS NULL, N'', N' - ' + b.d_trx_branch_name)))
                    WHEN 'ACC_BRANCH' THEN IIF(b.d_acc_branch IS NULL, NULL, CONCAT(b.d_acc_branch, IIF(b.d_acc_branch_name IS NULL, N'', N' - ' + b.d_acc_branch_name)))
                    WHEN 'CUSTOMER' THEN IIF(b.customer_id IS NULL, NULL, CONCAT(b.customer_id, IIF(b.customer_name IS NULL, N'', N' - ' + b.customer_name)))
                    WHEN 'ACTIVITY_BAND' THEN CASE b.d_activity WHEN 1 THEN N'1 transaction' WHEN 2 THEN N'2 - 5 transactions' WHEN 3 THEN N'6 - 20 transactions' WHEN 4 THEN N'21 - 100 transactions' WHEN 5 THEN N'Over 100 transactions' END
                END,
        g2sort  = CASE @group2
                    WHEN 'BAND' THEN b.d_band
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN 1 WHEN N'BKAM' THEN 2 ELSE 3 END
                    WHEN 'ACTIVITY_BAND' THEN b.d_activity
                    WHEN 'NONE' THEN NULL
                    ELSE 0
                END,
        g3key   = IIF(@group3 = 'NONE', N'~ALL', ISNULL(CASE @group3
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'BAND' THEN CAST(b.d_band AS nvarchar(20))
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN b.d_portfolio
                    WHEN 'CRM' THEN b.d_crm_code
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN b.d_inp_user
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN b.d_trx_region
                    WHEN 'TRX_BRANCH' THEN b.d_trx_branch
                    WHEN 'ACC_BRANCH' THEN b.d_acc_branch
                    WHEN 'CUSTOMER' THEN b.customer_id
                    WHEN 'ACTIVITY_BAND' THEN CAST(b.d_activity AS nvarchar(20))
                END, N'~NA')),
        g3label = CASE @group3
                    WHEN 'SUBTYPE' THEN b.d_subtype
                    WHEN 'DETAILED' THEN b.d_detailed
                    WHEN 'CHANNEL' THEN b.d_channel
                    WHEN 'INITIATED' THEN b.d_initiated
                    WHEN 'CURRENCY' THEN b.d_ccy
                    WHEN 'BAND' THEN NULL
                    WHEN 'MAIN_CLIENT_TYPE' THEN b.d_main_type
                    WHEN 'CLIENT_TYPE' THEN b.d_client_type
                    WHEN 'CLIENT_SUBTYPE' THEN b.d_client_sub
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN N'Branch CRM' WHEN N'BKAM' THEN N'BBD KAM/CRM' ELSE N'Blank' END
                    WHEN 'CRM' THEN IIF(b.d_crm_code IS NULL, NULL, CONCAT(b.d_crm_code, IIF(b.d_crm_name IS NULL, N'', N' - ' + b.d_crm_name)))
                    WHEN 'CRM_SECTOR' THEN b.d_crm_sector
                    WHEN 'CRM_DEPARTMENT' THEN b.d_crm_dept
                    WHEN 'INPUT_USER' THEN IIF(b.d_inp_user IS NULL, NULL, CONCAT(b.d_inp_user, IIF(b.d_inp_name IS NULL, N'', N' - ' + b.d_inp_name)))
                    WHEN 'INPUT_SECTOR' THEN b.d_inp_sector
                    WHEN 'INPUT_DEPARTMENT' THEN b.d_inp_dept
                    WHEN 'TRX_REGION' THEN ISNULL(b.d_trx_region_name, b.d_trx_region)
                    WHEN 'TRX_BRANCH' THEN IIF(b.d_trx_branch IS NULL, NULL, CONCAT(b.d_trx_branch, IIF(b.d_trx_branch_name IS NULL, N'', N' - ' + b.d_trx_branch_name)))
                    WHEN 'ACC_BRANCH' THEN IIF(b.d_acc_branch IS NULL, NULL, CONCAT(b.d_acc_branch, IIF(b.d_acc_branch_name IS NULL, N'', N' - ' + b.d_acc_branch_name)))
                    WHEN 'CUSTOMER' THEN IIF(b.customer_id IS NULL, NULL, CONCAT(b.customer_id, IIF(b.customer_name IS NULL, N'', N' - ' + b.customer_name)))
                    WHEN 'ACTIVITY_BAND' THEN CASE b.d_activity WHEN 1 THEN N'1 transaction' WHEN 2 THEN N'2 - 5 transactions' WHEN 3 THEN N'6 - 20 transactions' WHEN 4 THEN N'21 - 100 transactions' WHEN 5 THEN N'Over 100 transactions' END
                END,
        g3sort  = CASE @group3
                    WHEN 'BAND' THEN b.d_band
                    WHEN 'PORTFOLIO' THEN CASE b.d_portfolio WHEN N'BCRM' THEN 1 WHEN N'BKAM' THEN 2 ELSE 3 END
                    WHEN 'ACTIVITY_BAND' THEN b.d_activity
                    WHEN 'NONE' THEN NULL
                    ELSE 0
                END
    INTO #k
    FROM #b AS b
    LEFT JOIN #top AS t ON t.customer_id = b.customer_id
    OPTION (RECOMPILE);

    IF @dataset = 'SUMMARY'
    BEGIN
        WITH leaf AS
        (
            SELECT per, g1key, g2key, g3key,
                   g1label  = MAX(g1label),  g2label = MAX(g2label),  g3label = MAX(g3label),
                   g1sort   = MIN(g1sort),   g2sort  = MIN(g2sort),   g3sort  = MIN(g3sort),
                   trx      = SUM(trx_cnt),
                   vol_all  = SUM(amount_all),
                   vol_eur  = SUM(amount_eur),
                   vol_orig = SUM(amount),
                   comm     = SUM(commission_all),
                   max_eur  = MAX(max_amount_eur),
                   cust     = COUNT(DISTINCT customer_id)
            FROM #k
            GROUP BY per, g1key, g2key, g3key
        ),
        g1c AS
        (
            SELECT g1key,
                   cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
                   cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
            FROM #k
            GROUP BY g1key
        ),
        g2c AS
        (
            SELECT g1key, g2key,
                   cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
                   cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
            FROM #k
            GROUP BY g1key, g2key
        ),
        tc AS
        (
            SELECT cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
                   cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
            FROM #k
        )
        SELECT
            G1Key     = l.g1key,
            G1Label   = ISNULL(CASE WHEN @group1 = 'BAND' AND l.g1key <> N'~NA'
                                    THEN CASE WHEN TRY_CAST(l.g1key AS int) < 0 THEN N'< 0' WHEN @band_count IS NOT NULL AND TRY_CAST(l.g1key AS int) >= @band_count THEN N'Over ' + FORMAT(@band_count * @band_size, N'#,0') ELSE FORMAT(TRY_CAST(l.g1key AS int) * @band_size, N'#,0') + N' - ' + FORMAT((TRY_CAST(l.g1key AS int) + 1) * @band_size, N'#,0') END
                                    ELSE MAX(l.g1label) END, N'(not assigned)'),
            SortKey1  = CAST(IIF(l.g1key = N'~NA', 999, MIN(l.g1sort)) AS int),
            G2Key     = l.g2key,
            G2Label   = CASE WHEN @group2 = 'NONE' THEN NULL
                             ELSE ISNULL(CASE WHEN @group2 = 'BAND' AND l.g2key <> N'~NA'
                                              THEN CASE WHEN TRY_CAST(l.g2key AS int) < 0 THEN N'< 0' WHEN @band_count IS NOT NULL AND TRY_CAST(l.g2key AS int) >= @band_count THEN N'Over ' + FORMAT(@band_count * @band_size, N'#,0') ELSE FORMAT(TRY_CAST(l.g2key AS int) * @band_size, N'#,0') + N' - ' + FORMAT((TRY_CAST(l.g2key AS int) + 1) * @band_size, N'#,0') END
                                              ELSE MAX(l.g2label) END, N'(not assigned)') END,
            SortKey2  = CAST(IIF(l.g2key = N'~NA', 999, MIN(l.g2sort)) AS int),
            G3Key     = l.g3key,
            G3Label   = CASE WHEN @group3 = 'NONE' THEN NULL
                             ELSE ISNULL(CASE WHEN @group3 = 'BAND' AND l.g3key <> N'~NA'
                                              THEN CASE WHEN TRY_CAST(l.g3key AS int) < 0 THEN N'< 0' WHEN @band_count IS NOT NULL AND TRY_CAST(l.g3key AS int) >= @band_count THEN N'Over ' + FORMAT(@band_count * @band_size, N'#,0') ELSE FORMAT(TRY_CAST(l.g3key AS int) * @band_size, N'#,0') + N' - ' + FORMAT((TRY_CAST(l.g3key AS int) + 1) * @band_size, N'#,0') END
                                              ELSE MAX(l.g3label) END, N'(not assigned)') END,
            SortKey3  = CAST(IIF(l.g3key = N'~NA', 999, MIN(l.g3sort)) AS int),
            Trx_C     = CAST(SUM(IIF(l.per = 'C', l.trx, 0)) AS int),
            Trx_P     = CAST(SUM(IIF(l.per = 'P', l.trx, 0)) AS int),
            VolALL_C  = CAST(SUM(IIF(l.per = 'C', l.vol_all, 0)) AS decimal(19,2)),
            VolALL_P  = CAST(SUM(IIF(l.per = 'P', l.vol_all, 0)) AS decimal(19,2)),
            VolEUR_C  = CAST(SUM(IIF(l.per = 'C', l.vol_eur, 0)) AS decimal(19,2)),
            VolEUR_P  = CAST(SUM(IIF(l.per = 'P', l.vol_eur, 0)) AS decimal(19,2)),
            VolOrig_C = CAST(SUM(IIF(l.per = 'C', l.vol_orig, 0)) AS decimal(19,2)),
            Comm_C    = CAST(SUM(IIF(l.per = 'C', l.comm, 0)) AS decimal(19,2)),
            Comm_P    = CAST(SUM(IIF(l.per = 'P', l.comm, 0)) AS decimal(19,2)),
            MaxEUR_C  = CAST(MAX(IIF(l.per = 'C', l.max_eur, NULL)) AS decimal(19,2)),
            Cust_C    = CAST(SUM(IIF(l.per = 'C', l.cust, 0)) AS int),
            Cust_P    = CAST(SUM(IIF(l.per = 'P', l.cust, 0)) AS int),
            GCust_C   = CAST(MAX(g.cust_c) AS int),
            GCust_P   = CAST(MAX(g.cust_p) AS int),
            G2Cust_C  = CAST(MAX(g2.cust_c) AS int),
            G2Cust_P  = CAST(MAX(g2.cust_p) AS int),
            TCust_C   = CAST(MAX(t.cust_c) AS int),
            TCust_P   = CAST(MAX(t.cust_p) AS int)
        FROM leaf AS l
        JOIN g1c  AS g  ON g.g1key = l.g1key
        JOIN g2c  AS g2 ON g2.g1key = l.g1key AND g2.g2key = l.g2key
        CROSS JOIN tc AS t
        GROUP BY l.g1key, l.g2key, l.g3key
        ORDER BY SortKey1, G1Label, SortKey2, G2Label, SortKey3, G3Label;
        RETURN;
    END;

    /* ---- 12. Trend: first level x month / quarter ----------------------------------------- */
    WITH cell AS
    (
        SELECT per, g1key, bucket_key,
               g1label = MAX(g1label), g1sort = MIN(g1sort),
               trx     = SUM(trx_cnt),
               vol_all = SUM(amount_all),
               vol_eur = SUM(amount_eur),
               comm    = SUM(commission_all),
               cust    = COUNT(DISTINCT customer_id)
        FROM #k
        GROUP BY per, g1key, bucket_key
    ),
    bc AS
    (
        SELECT bucket_key,
               cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
               cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
        FROM #k
        GROUP BY bucket_key
    ),
    g1c AS
    (
        SELECT g1key,
               cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
               cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
        FROM #k
        GROUP BY g1key
    ),
    tc AS
    (
        SELECT cust_c = COUNT(DISTINCT IIF(per = 'C', customer_id, NULL)),
               cust_p = COUNT(DISTINCT IIF(per = 'P', customer_id, NULL))
        FROM #k
    )
    SELECT
        G1Key       = c.g1key,
        G1Label     = ISNULL(CASE WHEN @group1 = 'BAND' AND c.g1key <> N'~NA'
                                  THEN CASE WHEN TRY_CAST(c.g1key AS int) < 0 THEN N'< 0' WHEN @band_count IS NOT NULL AND TRY_CAST(c.g1key AS int) >= @band_count THEN N'Over ' + FORMAT(@band_count * @band_size, N'#,0') ELSE FORMAT(TRY_CAST(c.g1key AS int) * @band_size, N'#,0') + N' - ' + FORMAT((TRY_CAST(c.g1key AS int) + 1) * @band_size, N'#,0') END
                                  ELSE MAX(c.g1label) END, N'(not assigned)'),
        SortKey1    = CAST(IIF(c.g1key = N'~NA', 999, MIN(c.g1sort)) AS int),
        BucketKey   = c.bucket_key,
        BucketLabel = MAX(COALESCE(
                          CASE @time_grain WHEN 'MONTH'   THEN LEFT(d.MonthName, 3) + N' ' + CAST(d.YearId AS nvarchar(4))
                                           WHEN 'QUARTER' THEN d.QuarterName + N' ' + CAST(d.YearId AS nvarchar(4)) END,
                          CASE @time_grain WHEN 'MONTH'   THEN CONCAT(LEFT(DATENAME(MONTH, bd.first_day), 3), N' ', c.bucket_key / 100)
                                           ELSE CONCAT(N'Q', c.bucket_key % 10, N' ', c.bucket_key / 10) END)),
        Trx_C       = CAST(SUM(IIF(c.per = 'C', c.trx, 0)) AS int),
        Trx_P       = CAST(SUM(IIF(c.per = 'P', c.trx, 0)) AS int),
        VolALL_C    = CAST(SUM(IIF(c.per = 'C', c.vol_all, 0)) AS decimal(19,2)),
        VolALL_P    = CAST(SUM(IIF(c.per = 'P', c.vol_all, 0)) AS decimal(19,2)),
        VolEUR_C    = CAST(SUM(IIF(c.per = 'C', c.vol_eur, 0)) AS decimal(19,2)),
        VolEUR_P    = CAST(SUM(IIF(c.per = 'P', c.vol_eur, 0)) AS decimal(19,2)),
        Comm_C      = CAST(SUM(IIF(c.per = 'C', c.comm, 0)) AS decimal(19,2)),
        Comm_P      = CAST(SUM(IIF(c.per = 'P', c.comm, 0)) AS decimal(19,2)),
        Cust_C      = CAST(SUM(IIF(c.per = 'C', c.cust, 0)) AS int),
        Cust_P      = CAST(SUM(IIF(c.per = 'P', c.cust, 0)) AS int),
        BCust_C     = CAST(MAX(bc.cust_c) AS int),
        BCust_P     = CAST(MAX(bc.cust_p) AS int),
        G1Cust_C    = CAST(MAX(g.cust_c) AS int),
        G1Cust_P    = CAST(MAX(g.cust_p) AS int),
        TCust_C     = CAST(MAX(t.cust_c) AS int),
        TCust_P     = CAST(MAX(t.cust_p) AS int)
    FROM cell AS c
    JOIN bc   ON bc.bucket_key = c.bucket_key
    JOIN g1c  AS g ON g.g1key = c.g1key
    CROSS JOIN tc AS t
    CROSS APPLY (SELECT first_day = CASE @time_grain
                                        WHEN 'MONTH'   THEN DATEFROMPARTS(c.bucket_key / 100, c.bucket_key % 100, 1)
                                        WHEN 'QUARTER' THEN DATEFROMPARTS(c.bucket_key / 10, (c.bucket_key % 10 - 1) * 3 + 1, 1)
                                    END) AS bd
    LEFT JOIN ref.date AS d ON d.DateId = bd.first_day
    WHERE @time_grain IN ('MONTH', 'QUARTER')
    GROUP BY c.g1key, c.bucket_key
    ORDER BY SortKey1, G1Label, BucketKey;
END;

GO
--#END [rep].[usp_rpt_trx_summary]

--#BEGIN [tst].[usp_rpt_trx_detailed] | SQL_STORED_PROCEDURE | modified 2026-12-09 16:16:47 | chars 103013 | sha256 A08A05CCB6E363A35267A47F9CCE1AA8D5E32054644672A38ABB8E4AF9B91465
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO







/* =====================================================================================
   rep.usp_rpt_trx_detailed  -  all detailed transaction reports (one block per report)
   -------------------------------------------------------------------------------------
   Changed 06-Nov-2026
   - Client type and CRM / KAM (@ClientView): TRX = as at the transaction (the view's columns, as
     before); END = as at the end of the period chosen: @BookDateTo, at most the last loaded book
     date, resolved by rep.usp_client_as_at - the same procedure rep.usp_rpt_trx_summary uses.
     Only the client type and CRM / KAM columns change; the rows of the report never do.
     Offered by: HIGH_VALUE, CASH, INCOMING, OUTGOING, INTERNAL_TRANSFER, STANDING_ORDER,
     DIRECT_DEBIT, EBANKING, MT101, POS_ECOMMERCE, SMART_CASH, SWIFT, ECOMMERCE.
     Not by ATM, POS, BRANCH (terminal / teller reports: always as at the transaction).
   - INTERNAL_TRANSFER: the filters of its summary reports (@MainClientTypes, @PortfolioTypes,
     @ExcludeOwnAccounts) on the primary customer (ref.trx_type_rid.primary_client), the customer
     filters on the primary customer too, and Primary_Customer_ID for the customer count - so the
     detail gives the same figures as CIT Transactions / Managers / Customers.
   - Commission currency is the currency code (it showed the numeric code when there was a commission).
   - CASH / ATM: CRM / KAM name and account currency taken from the view (the extra lookups gave
     blank names and could repeat rows); CASH keeps customers whose client type is not mapped.
   - INCOMING / OUTGOING: Exchange_Rate is the rate itself (was text rounded to 2 decimals).
   - SWIFT: transactions without a detailed type can be selected ('(Blank)', as in INCOMING / OUTGOING).
   - BRANCH: the branch and input user lists leave out branch 001, like the report.
   - New datasets: INFO (date used for "end of period"), LIST_MAINCLIENT_TYPE; the INTERNAL_TRANSFER
     type list comes from ref.trx_type_rid (fast, always valid for drill-through).
   Changed 19-Nov-2026
   - INTERNAL_TRANSFER, "as at the end of the period": the primary customer takes its end-of-period
     client type and CRM / KAM only if it is still a customer then (a main type, not 103 = non-customer);
     otherwise it keeps its position at the transaction - the one that passed the report's rule. So no
     row shows a non-customer as primary customer; the rows of the report never change.
   - INTERNAL_TRANSFER / LIST_MAINCLIENT_TYPE: without the non-customer main type (103) and without
     "Not assigned"; every main type the prompt offers = no filter (as in the summary procedure), so a row
     without a main type (only possible with a gap in ref.DimMappClient) still counts.
   Changed 09-Dec-2026
   - BRANCH (MAIN, LIST_INPUT_USER): the branch and input user lists are split once into temp tables
     that take the view's own column type, instead of IN (SELECT value FROM STRING_SPLIT(...)) on the
     NVARCHAR(MAX) parameters: the optimizer now knows how many values were chosen (STRING_SPLIT is always
     estimated at 50 rows) and compares values of the same type. Same rows as before.
   - BRANCH / MAIN: only the 29 columns the report shows (dropped: Debit/Credit_Account_Branch,
     Debit/Credit_Account_Currency, Customer_Initiated_Indicator, Cash_ordering_customer_id / _name,
     valid_user_id, valid_user_name).
   - BRANCH / LIST_INPUT_USER: sorted by name.
   ===================================================================================== */
CREATE PROCEDURE [tst].[usp_rpt_trx_detailed]
    @Report         VARCHAR(30),                 -- see the list above
    @Dataset        VARCHAR(30)    = 'MAIN',     -- 'MAIN' = the report's data; 'LIST_...' = a drop-down list
    @BookDateFrom   DATE,                        -- every report
    @BookDateTo     DATE,                        -- every report
    @Subtypes       NVARCHAR(MAX)  = NULL,       -- trx_subtype list:        Cash @T, E-Banking @T, MT101 @Type
    @DetailedTypes  NVARCHAR(MAX)  = NULL,       -- trx_detailed_type list:  SWIFT @Type   (E-Banking: optional)
    @Channels       NVARCHAR(MAX)  = NULL,       -- channel list:            Cash @CH
    @OnUs           NVARCHAR(100)  = NULL,       -- 'Yes' / 'No' list:       ATM @OnUs, POS @R
	@Branches       NVARCHAR(MAX)  = NULL,       -- branch id list:          Branch @Branch
    @InputUsers     NVARCHAR(MAX)  = NULL,       -- input user names list:   Branch @User
    @CustomerID     NVARCHAR(100)  = NULL,       -- Cash ('' or NULL = all)
    @Currency       NVARCHAR(4000) = NULL,       -- currency list:           High Value @Currency
    @Amount         DECIMAL(18, 3) = NULL,       -- High Value @Amount
    @customername   NVARCHAR(MAX) = NULL,
    @SsrsUserName   NVARCHAR(128)  = NULL,       -- =User!UserID
    @ClientView     VARCHAR(10)    = 'TRX',      -- client type and CRM / KAM: 'TRX' as at the transaction, 'END' as at the end of the period
    @MainClientTypes NVARCHAR(4000) = NULL,      -- Internal Transfer: main client type list (| separated, 'Not assigned' = none)
    @PortfolioTypes NVARCHAR(4000) = NULL,       -- Internal Transfer: BCRM / BKAM / OTHER list
    @ExcludeOwnAccounts BIT        = 0           -- Internal Transfer: 1 = leave out transfers between own accounts
AS
BEGIN
    SET NOCOUNT ON;

    IF @Report IS NULL OR @Dataset IS NULL
       OR NOT (   (@Dataset IN ('MAIN', 'INFO') AND @Report IN ('HIGH_VALUE', 'CASH', 'INCOMING', 'OUTGOING', 'INTERNAL_TRANSFER', 'STANDING_ORDER', 'DIRECT_DEBIT', 'ATM',
                                                     'BRANCH', 'EBANKING', 'MT101', 'POS', 'POS_ECOMMERCE', 'SMART_CASH', 'SWIFT', 'ECOMMERCE'))
               OR (@Report = 'ATM'      AND @Dataset = 'LIST_ONUS')
               OR (@Report = 'BRANCH'   AND @Dataset = 'LIST_INPUT_USER')
               OR (@Report = 'EBANKING' AND @Dataset = 'LIST_SUBTYPE')
               OR (@Report = 'SWIFT'    AND @Dataset = 'LIST_DETAILED_TYPE')
               OR (@Report = 'OUTGOING' AND @Dataset IN ('LIST_DETAILED_TYPE', 'LIST_CHANNEL'))   -- ADDED
               OR (@Report = 'INCOMING' AND @Dataset = 'LIST_DETAILED_TYPE')                      -- ADDED
               OR (@Report = 'INTERNAL_TRANSFER' AND @Dataset IN ('LIST_SUBTYPE', 'LIST_MAINCLIENT_TYPE'))
			   OR (@Report = 'BRANCH'   AND @Dataset = 'LIST_BRANCH'))
        THROW 60040, 'rep.usp_rpt_trx: unknown @Report / @Dataset combination.', 1;

    -- Drop-down lists set the identity too (they read the secured view) but do
    -- not write an audit row: one row per report run, from the MAIN dataset.
    DECLARE @write_log BIT = CASE WHEN @Dataset = 'MAIN' THEN 1 ELSE 0 END;

    EXEC sec.usp_begin_report_session @report_code    = 'RPT_CTT',
                                      @ssrs_user_name = @SsrsUserName,
                                      @write_log      = @write_log;

    /* Client type and CRM / KAM: 'END' = as at the end of the period = @BookDateTo, at most the last
       loaded book date (the date the summary reports use for the same option). */
    SET @ClientView         = CASE WHEN @ClientView IN ('END', 'TODAY') THEN 'END' ELSE 'TRX' END;
    SET @MainClientTypes    = NULLIF(@MainClientTypes, N'');
    -- Internal Transfer: every main type the prompt offers = no filter (same rule as rep.usp_rpt_trx_summary)
    IF @Report = 'INTERNAL_TRANSFER' AND @MainClientTypes IS NOT NULL
       AND NOT EXISTS (SELECT d.OBA_MAINCLIENT_TYPE FROM ref.DimMappClient AS d
                       WHERE ISNULL(d.OBA_MAINCLIENT_TYPE_CODE, '') <> '103' AND d.OBA_MAINCLIENT_TYPE IS NOT NULL
                       EXCEPT
                       SELECT s.value FROM STRING_SPLIT(@MainClientTypes, '|') AS s)
        SET @MainClientTypes = NULL;
    SET @PortfolioTypes     = NULLIF(@PortfolioTypes, N'');
    SET @ExcludeOwnAccounts = ISNULL(@ExcludeOwnAccounts, 0);

    DECLARE @data_to date = (SELECT MAX(book_dt) FROM rep.trx_summary_daily);
    DECLARE @as_at   date = CASE WHEN @data_to IS NOT NULL AND @BookDateTo > @data_to THEN @data_to ELSE @BookDateTo END;

    IF @Dataset = 'INFO'
    BEGIN
        SELECT As_At_Date = CAST(@as_at AS datetime),
               Data_To    = CAST(@data_to AS datetime);
        RETURN;
    END;

    -- customers of the report rows -> client type and CRM / KAM as at @as_at (rep.usp_client_as_at)
    CREATE TABLE #client_as_at
    (
        customer_key        bigint         NOT NULL PRIMARY KEY,
        customer_name       nvarchar(400)  NULL,
        client_id_type      varchar(50)    NULL,
        crm_code            nvarchar(50)   NULL,
        crm_name            nvarchar(400)  NULL,
        crm_portfolio       nvarchar(100)  NULL,
        crm_sector_code     nvarchar(100)  NULL,
        crm_sector          nvarchar(400)  NULL,
        crm_department_code nvarchar(100)  NULL,
        crm_department      nvarchar(400)  NULL
    );

    -- client types, one row per id (same as rep.usp_rpt_trx_summary)
    SELECT id                       = d.id,
           OBA_MAINCLIENT_TYPE      = MAX(d.OBA_MAINCLIENT_TYPE),
           OBA_CLIENT_TYPE          = MAX(d.OBA_CLIENT_TYPE),
           OBA_SUBCLIENT_TYPE       = MAX(d.OBA_SUBCLIENT_TYPE),
           OBA_MAINCLIENT_TYPE_CODE = MAX(d.OBA_MAINCLIENT_TYPE_CODE)
    INTO #dmc
    FROM ref.DimMappClient AS d
    WHERE @ClientView = 'END'
    GROUP BY d.id;

    /*==========================================================================
      REPORT DATA (@Dataset = 'MAIN'): one block per report script
    ==========================================================================*/
    /*-- HIGH_VALUE: Customer High Value Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'HIGH_VALUE'
    BEGIN
        SELECT

                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_channel                                                               AS Channel
               ,a.prod_desc_cbs                                                         AS Product_Description
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                     AS Transaction_Currency
               ,a.trx_amount_all_eod                                                     AS Transaction_Amount_ALL
               ,a.trx_amount_eur                      AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code ELSE a.commission_ccy
                END                                                                     AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_amount                                                          AS Debit_Amount
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                  AS Debit_crm_managing_name
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_amount                                                         AS Credit_Amount
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                  AS Credit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
        INTO #r_hv

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.client_activity=1
            AND a.client_initiated=1
            AND a.book_dt between  @BookDateFrom AND @BookDateTo
            AND a.trx_amount > @Amount
             and a.trx_currency_code   IN (SELECT s.value FROM STRING_SPLIT(@Currency, '|') AS s)
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_hv UNION SELECT k_cre FROM #r_hv) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id     = ed.crm_code,
                Debit_crm_managing_name   = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_crm_managing_id    = ec.crm_code,
                Credit_crm_managing_name  = ec.crm_name
            FROM #r_hv AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_hv DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_hv;
        RETURN;
    END;

    /*-- CASH: Customer Cash Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'CASH'
    BEGIN
        SELECT
                a.input_dt                                                                                        AS Input_Date
               ,a.book_dt                                                                                         AS Book_Date
               ,a.trx_type                                                                                        AS Transaction_Main_Name
               ,a.trx_subtype                                                                                     AS Transaction_Type_Name
               ,a.trx_channel                                                                                         AS Transaction_Channel
               ,a.trx_detailed_type                                                                               AS Transaction_SubType_Name
               ,a.trx_branch_id                                                                                   AS Transaction_Branch_ID
               ,a.trx_branch_name                                                                                AS Transaction_Branch_Name
               ,a.trx_amount                                                                                      AS Transaction_Amount
               ,a.trx_currency_code                                                                                     AS Transaction_Currency
               ,a.trx_amount_all_eod                                                                               AS Transaction_Amount_ALL
               ,a.trx_amount_eur                                                                                  AS Transaction_Amount_EUR
               ,ISNULL(a.commission_fee,0.00)                                                                    AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
               ,ISNULL(a.commission_fee_all,0.00)                                                                AS Commission_Amount_ALL
               ,leg.Account_Branch                                                                                AS Account_Branch
               ,leg.Account_ID                                                                                    AS Account_ID
               ,leg.Account_Ccy_Code                                                                              AS Account_Currency
               ,leg.Booked_amount                                                                                 AS Booked_amount
               ,leg.Customer_ID                                                                                   AS Customer_ID
               ,leg.Customer_Name                                                                                 AS Customer_Name
               ,mm.OBA_MAINCLIENT_TYPE                                                                            AS Customer_Main_type
               ,mm.oba_client_type                                                                                AS Customer_Type
               ,leg.crm_managing_id                                                                               AS crm_managing_id
               ,leg.crm_managing_name                                                                             AS crm_managing_name
               ,a.trx_id
               ,a.trx_desc
               ,leg.Leg_Type                                                                                      AS Leg_Type -- 'Debit' / 'Credit';
			   ,a.cash_ordering_customer_id
			   ,a.cash_ordering_customer_name
               ,leg.customer_key                                                       AS k_leg
        INTO #r_cash

        FROM rpt.vw_fact_daily_trx_Secured a

        -- Pivot debit/credit into one row each per transaction
        CROSS APPLY (VALUES
            ('Debit',  a.debit_acc_branch_id,  a.debit_account_id,  a.debit_ccy_code,  a.debit_amount,  a.debit_customer_id,  a.debit_customer_name,  a.id_cl_deb, a.crm_managing_id_deb,  a.debit_crm_managing_name,  a.debit_customer_key),
            ('Credit', a.credit_acc_branch_id, a.credit_account_id, a.credit_ccy_code, a.credit_amount, a.credit_customer_id, a.credit_customer_name, a.id_cl_cr,  a.crm_managing_id_cred, a.credit_crm_managing_name, a.credit_customer_key) )
            leg (Leg_Type, Account_Branch, Account_ID, Account_Ccy_Code, Booked_amount, Customer_ID, Customer_Name, id_cl, crm_managing_id, crm_managing_name, customer_key)

        -- client type of the leg's customer (LEFT JOIN: a customer whose client type is not mapped is kept)
        LEFT JOIN ref.DimMappClient mm
            ON mm.id = leg.id_cl

        WHERE a.trx_status = 'V'
            AND a.client_activity = 1
            AND a.client_initiated = 1
            AND a.trx_type_code = 'CSH'
            AND leg.Customer_ID <> '010557227'
            AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
            AND a.trx_subtype IN (SELECT s.value FROM STRING_SPLIT(@Subtypes, '|') AS s)
            AND a.trx_channel IN (SELECT s.value FROM STRING_SPLIT(@Channels, '|') AS s)
            AND (@CustomerID IS NULL OR @CustomerID = '' OR leg.Customer_ID = @CustomerID )
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_leg FROM #r_cash) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Customer_Main_type = ml.OBA_MAINCLIENT_TYPE,
                Customer_Type      = ml.OBA_CLIENT_TYPE,
                crm_managing_id    = el.crm_code,
                crm_managing_name  = el.crm_name
            FROM #r_cash AS r
            LEFT JOIN #client_as_at AS el ON el.customer_key = r.k_leg
            LEFT JOIN #dmc          AS ml ON ml.id = el.client_id_type;
        END;

        ALTER TABLE #r_cash DROP COLUMN k_leg;
        SELECT * FROM #r_cash;
        RETURN;
    END;

    /*-- INCOMING: Incoming Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'INCOMING'
    BEGIN
        SELECT
          a.book_dt																						AS Book_Date,
          a.value_dt																					AS Value_Date,
          a.trx_subtype																					AS Transaction_Type_Name,
          a.trx_detailed_type																			AS Transaction_Detailedtype_Name,   -- CHANGED: alias was Transaction_Subtype_Name
          a.prod_code_cbs																				AS Transaction_ProductCode_Name,
          a.trx_amount																					AS Transaction_Amount,
          a.trx_currency_code																			AS Transaction_Currency,
          a.fx_rate																						AS Exchange_Rate,
          a.trx_amount_all_eod																			AS Transaction_Amount_ALL,
          a.trx_amount_eur																				AS Transaction_Amount_EUR,
          a.credit_acc_branch_id																		AS Credit_Account_Branch,
          a.credit_acc_branch_name																		AS Credit_Account_Branch_Name,
          a.credit_account_id																			AS Credit_Account_ID,
          a.credit_ccy_code																				AS Credit_Account_Currency,
          a.credit_customer_id																			AS Credit_Customer_ID,
          a.credit_customer_name																		AS Credit_Customer_Name,
          a.credit_oba_mainclient_type																	AS Credit_Customer_Main_type,
          a.credit_oba_subclient_type																	AS Credit_Customer_SubType,
          a.crm_managing_id_cred																		AS Credit_CRM_Managing_ID,
          a.credit_crm_managing_name																	AS Credit_CRM_Managing_Name,
          a.cred_crm_sector																				AS Sector_Branch,
          a.beneficiary_iban																			AS Beneficiary_IBAN,
          CONCAT(
            a.creditor_address_1,
            ' ',
            a.creditor_address_2,
            ' ',
            a.creditor_address_3
          )																								AS Creditor_Address,
          a.correspondent_bank_id																		AS Correspondent_Bank_ID,
          a.correspondent_bank_name																		AS Correspondent_Bank_Name, 
          a.ordering_bank_id																			AS Ordering_Bank_ID,
          a.ordering_bank_name																			AS Ordering_Bank_Name,
          a.ordering_customer																			AS Ordering_Customer,
          a.ordering_iban																				AS Ordering_iban,
          CONCAT(
            a.debtor_address_1,
            ' ',
            a.debtor_address_2,
            ' ',
            a.debtor_address_3
          )																								AS Debtor_Address,
          a.debtor_country_name																			AS Debtor_Country,
          CASE
            WHEN a.is_cross_bordered = 1 THEN 'Yes'
            ELSE 'No'
          END																							AS Is_Cross_Bordered,
          a.trx_id																						AS Transaction_ID,
          a.external_trx_id																				AS External_Transaction_ID,
          a.charge_bearer																				AS Charge_bearer,
          ISNULL(a.charge_fee_all, 0)																	AS Charge_fee_all,
          ISNULL(a.charge_fee, 0)																		AS Charge_fee,
          a.charge_ccy_code																				AS Charge_ccy,
		  a.commission_fee                                                                              AS Commission_Amount,
		  a.commission_fee_all                                                                          AS Commission_Amount_ALL,
		  a.commission_ccy                                                                              AS Commission_Currency,
          a.trx_desc																					AS Transaction_Description,
          a.input_user_id																				AS Input_User_ID,
          a.input_user_name																				AS Input_user_name,
          a.valid_user_id																				AS Valid_User_ID,
          a.valid_user_name																				AS Valid_User_Name,
		  a.prod_desc_cbs																				AS Product_Description,
          a.credit_customer_key                                                                         AS k_cre,
		  a.initial_dts
        INTO #r_inc
        FROM
          rpt.vw_fact_daily_trx_Secured a

        WHERE
          a.trx_status = 'V'
          AND a.client_activity = '1'
          AND a.client_initiated = '1'
          AND a.trx_subtype_code = 'INC'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
          -- ADDED: optional filters of Incoming Transactions Detailed (NULL / '' = all)
          AND (@DetailedTypes IS NULL
               OR ISNULL(a.trx_detailed_type, N'(Blank)') IN (SELECT d.value FROM STRING_SPLIT(@DetailedTypes, '|') AS d))
          AND (NULLIF(TRIM(@CustomerID), '') IS NULL OR TRIM(a.credit_customer_id) = TRIM(@CustomerID))
          AND (NULLIF(TRIM(@customername), '') IS NULL OR a.credit_customer_name LIKE '%' + TRIM(@customername) + '%')
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_cre FROM #r_inc) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                Credit_Customer_SubType   = mc.OBA_SUBCLIENT_TYPE,
                Credit_CRM_Managing_ID    = ec.crm_code,
                Credit_CRM_Managing_Name  = ec.crm_name,
                Sector_Branch             = ec.crm_sector
            FROM #r_inc AS r
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_inc DROP COLUMN k_cre;
        SELECT * FROM #r_inc;
        RETURN;
    END;

    /*-- OUTGOING: Outgoing Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'OUTGOING'
    BEGIN
        SELECT  a.book_dt                                                                            AS Book_Date
               ,a.value_dt                                                                           as Value_Date
               ,a.trx_subtype                                                                        AS Transaction_Type_Name
               ,a.trx_detailed_type                                                                  AS Transaction_Detailedtype_Name   -- CHANGED: alias was Transaction_Subtype_Name
               ,a.prod_code_cbs                                                                      AS Transaction_ProductCode_Name
               ,a.trx_channel                                                                        as Transaction_Channel
               ,a.trx_branch_id                                                                      AS Transaction_Branch_ID
               ,a.trx_branch_name                                                                    AS Transaction_Branch_Name
               ,a.trx_amount                                                                         AS Transaction_Amount
               ,a.trx_currency_code                                                                  AS Transaction_Currency
               ,a.fx_rate                                                                            AS Exchange_Rate
               ,a.trx_amount_all_eod                                                                 AS Transaction_Amount_ALL
               ,a.trx_amount_eur                                                                     AS Transaction_Amount_EUR
               ,a.debit_acc_branch_id                                                                AS Debit_Account_Branch
               ,a.debit_acc_branch_name                                                              AS Debit_Account_Branch_Name
               ,a.debit_account_id                                                                   AS Debit_Account_ID
               ,a.debit_ccy_code                                                                     AS Debit_Account_Currency
               ,a.debit_customer_id                                                                  AS Debit_Customer_ID
               ,a.debit_customer_name                                                                AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                          AS Debit_Customer_Main_type
               ,a.debit_oba_subclient_type                                                           AS Debit_Customer_SubType
               ,a.crm_managing_id_deb                                                                AS Debit_CRM_Managing_ID
               ,a.debit_crm_managing_name                                                            AS Debit_CRM_Managing_Name
               ,a.deb_crm_sector																	 AS Sector_Branch
               ,a.ordering_iban                                                                      AS Ordering_IBAN
               ,concat(a.debtor_address_1,' ',a.debtor_address_2,' ',a.debtor_address_3)             AS Debtor_Address
               ,a.correspondent_bank_id                                                              as Correspondent_Bank_ID
               ,a.correspondent_bank_name                                                            as Correspondent_Bank_Name
               ,a.beneficiary_bank_id                                                                AS Beneficiary_Bank_ID
               ,a.beneficiary_bank_name                                                              AS Beneficiary_Bank_Name
               ,a.beneficiary_customer                                                               AS Beneficiary_Customer
               ,a.beneficiary_iban                                                                   AS Beneficiary_IBAN
               ,concat(a.creditor_address_1,' ',a.creditor_address_2,' ',a.creditor_address_3)       AS Creditor_Address
               ,a.creditor_country_name                                                              AS Creditor_Country
               ,CASE WHEN a.is_cross_bordered = '1' THEN 'Yes'  ELSE 'No' END Is_Cross_Bordered
               ,a.trx_id                                                                             AS Transaction_ID
               ,a.external_trx_id                                                                    AS External_Transaction_ID
               ,a.charge_bearer                                                                      AS Charge_bearer
               ,ISNULL(a.charge_fee_all, 0)															 AS Charge_fee_all
			   ,ISNULL(a.charge_fee, 0)																 AS Charge_fee
               ,a.charge_ccy_code                                                                    AS Charge_ccy
			   ,a.commission_fee                                                                     AS Commission_Amount
			   ,a.commission_fee_all                                                                 AS Commission_Amount_ALL
			   ,a.commission_ccy                                                                     AS Commission_Currency
               ,a.trx_desc                                                                           AS Transaction_Description
               ,a.sec_ref_no                                                                         as Source_Code_Reference_no
               ,a.counterparty_value_date                                                            as Counterparty_Value_Date
               ,a.input_user_id                                                                      as Input_User_ID
               ,a.input_user_name                                                                    AS Input_user_name
               ,a.valid_user_id                                                                      AS Valid_User_ID
               ,a.valid_user_name                                                                    AS Valid_user_name
			   ,a.prod_desc_cbs																		 AS Product_Description
               ,a.debit_customer_key                                                   AS k_deb
        INTO #r_out

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
        AND a.client_activity = 1
        AND a.client_initiated = 1
        AND a.trx_subtype_code = 'OUT'
        AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        -- ADDED: optional filters of Outgoing Transactions Detailed (NULL / '' = all)
        AND (@DetailedTypes IS NULL
             OR ISNULL(a.trx_detailed_type, N'(Blank)') IN (SELECT d.value FROM STRING_SPLIT(@DetailedTypes, '|') AS d))
        AND (@Channels IS NULL
             OR ISNULL(a.trx_channel, N'(Blank)') IN (SELECT c.value FROM STRING_SPLIT(@Channels, '|') AS c))
        AND (NULLIF(TRIM(@CustomerID), '') IS NULL OR TRIM(a.debit_customer_id) = TRIM(@CustomerID))
        AND (NULLIF(TRIM(@customername), '') IS NULL OR a.debit_customer_name LIKE '%' + TRIM(@customername) + '%')
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_out) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_SubType   = md.OBA_SUBCLIENT_TYPE,
                Debit_CRM_Managing_ID    = ed.crm_code,
                Debit_CRM_Managing_Name  = ed.crm_name,
                Sector_Branch            = ed.crm_sector
            FROM #r_out AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type;
        END;

        ALTER TABLE #r_out DROP COLUMN k_deb;
        SELECT * FROM #r_out;
        RETURN;
    END;

    /*-- INTERNAL_TRANSFER: Customer Internal Transfer Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'INTERNAL_TRANSFER'
    BEGIN
        SELECT
                a.input_dt                                                                                                                  AS Input_Date
               ,a.book_dt                                                                                                                   AS Book_Date
               ,a.trx_branch_id                                                                                                             AS Transaction_Branch_ID
               ,a.trx_branch_name                                                                                                          AS Transaction_Branch_Name
               ,a.trx_id                                                                                                                    AS Transaction_ID
               ,a.trx_channel                                                                                                                   AS Channel
               ,a.trx_subtype                                                                                                               AS Transaction_Type_Name
               ,a.trx_detailed_type                                                                                                         AS Transaction_Detailedtype_Name   -- CHANGED: alias was Transaction_Subtype_Name
			   ,a.trx_desc_cbs                                                                                                              as Transaction_Description_CBS
               ,a.trx_amount                                                                                                                AS Transaction_Amount
               ,a.trx_currency_code                                                                                                         AS Transaction_Currency
               ,a.trx_amount_all_eod                                                                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                                   AS Transaction_Amount_EUR
               ,a.commission_fee                                                                                                            AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END       AS Commission_Currency
               ,a.commission_fee_all                                                                                                        AS Commission_Amount_ALL
               ,a.debit_account_id                                                                                                          AS Debit_Account_ID
               ,a.debit_customer_id                                                                                                         AS Debit_Customer_ID
               ,a.debit_customer_name                                                                                                       AS Debit_Customer_Name
               ,a.debit_amount                                                                                                              AS Debit_Amount
               ,a.debit_ccy_code                                                                                                             AS Debit_Currency
               ,a.debit_oba_mainclient_type                                                                                               AS Debit_Customer_Main_Type
               ,a.debit_oba_subclient_type                                                                                                AS Debit_Customer_SubType
               ,a.crm_managing_id_deb                                                                                                       AS Debit_CRM_CODE
               ,a.debit_crm_managing_name                                                                                      AS Debit_CRM_NAME
               ,a.credit_account_id                                                                                                         AS Credit_Account_ID
               ,a.credit_customer_id                                                                                                        AS Credit_Customer_ID
               ,a.credit_customer_name                                                                                                      AS Credit_Customer_Name
               ,a.credit_amount                                                                                                             AS Credit_Amount
               ,a.credit_ccy_code                                                                                                            AS Credit_Currency
               ,a.credit_oba_mainclient_type                                                                                              AS Credit_Customer_Main_Type
               ,a.credit_oba_subclient_type                                                                                               AS Credit_Customer_SubType
               ,a.crm_managing_id_cred                                                                                                      AS Credit_CRM_CODE
               ,a.credit_crm_managing_name                                                                                      AS Credit_CRM_NAME
               ,a.input_user_id                                                                                                             AS Input_UserID
               ,a.input_user_name                                                                                    AS Input_UserName
               ,a.valid_user_id                                                                                                             AS Validate_UserID
               ,a.valid_user_name                                                                                   AS Validate_User_Name
               ,a.trx_desc                                                                                                                AS Transaction_Description
               ,CASE a.rid_primary_client WHEN 'C' THEN a.credit_customer_id WHEN 'D' THEN a.debit_customer_id END                        AS Primary_Customer_ID
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
               ,a.rid_primary_client                                                   AS p_role
               ,a.pcl_oba_mainclient_type                                              AS p_main_type
               ,CASE a.rid_primary_client WHEN 'C' THEN a.cred_crm_portfolio_type WHEN 'D' THEN a.deb_crm_portfolio_type END AS p_portfolio
        INTO #r_it

        FROM [rpt].[vw_fact_daily_trx_Secured] a

        WHERE a.trx_status = 'V'
            AND a.trx_type_code = 'INTT'
            AND a.client_activity = '1'
            AND a.trx_subtype_code not in ('BINT', 'LON', 'DEV')
			AND a.pcl_oba_mainclient_type_code <> '103'
            AND a.trx_subtype IN (SELECT s.value FROM STRING_SPLIT(@Subtypes, '|') AS s)
			AND NOT (a.trx_detailed_type_code = 'SAL' AND a.credit_oba_subclient_type_code = '1010')
               -- customer filters on the primary customer (the debit customer for every Internal Transfer type of the RID)
               AND (
                    NULLIF(TRIM(@customerid), '') IS NULL
                    OR TRIM(CASE a.rid_primary_client WHEN 'C' THEN a.credit_customer_id WHEN 'D' THEN a.debit_customer_id END) = TRIM(@customerid)
                )
                AND (
                    NULLIF(TRIM(@customername), '') IS NULL
                    OR CASE a.rid_primary_client WHEN 'C' THEN a.credit_customer_name WHEN 'D' THEN a.debit_customer_name END LIKE '%' + TRIM(@customername) + '%'
                )
               AND (@ExcludeOwnAccounts = 0 OR ISNULL(a.is_same_cust, 0) = 0)
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_it UNION SELECT k_cre FROM #r_it) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            -- the primary customer takes its end-of-period position only if it is still a customer then (a main
            -- type, not 103 = non-customer); otherwise it keeps its position at the transaction, the one that passed
            -- the report's rule. The other customer of the transfer: always as at the end of the period, as before.
            UPDATE r
            SET Debit_Customer_Main_Type  = IIF(f.deb_end = 1, md.OBA_MAINCLIENT_TYPE, r.Debit_Customer_Main_Type),
                Debit_Customer_SubType    = IIF(f.deb_end = 1, md.OBA_SUBCLIENT_TYPE,  r.Debit_Customer_SubType),
                Debit_CRM_CODE            = IIF(f.deb_end = 1, ed.crm_code,            r.Debit_CRM_CODE),
                Debit_CRM_NAME            = IIF(f.deb_end = 1, ed.crm_name,            r.Debit_CRM_NAME),
                Credit_Customer_Main_Type = IIF(f.cre_end = 1, mc.OBA_MAINCLIENT_TYPE, r.Credit_Customer_Main_Type),
                Credit_Customer_SubType   = IIF(f.cre_end = 1, mc.OBA_SUBCLIENT_TYPE,  r.Credit_Customer_SubType),
                Credit_CRM_CODE           = IIF(f.cre_end = 1, ec.crm_code,            r.Credit_CRM_CODE),
                Credit_CRM_NAME           = IIF(f.cre_end = 1, ec.crm_name,            r.Credit_CRM_NAME),
                p_main_type               = CASE r.p_role WHEN 'C' THEN IIF(f.cre_end = 1, mc.OBA_MAINCLIENT_TYPE, r.p_main_type)
                                                          WHEN 'D' THEN IIF(f.deb_end = 1, md.OBA_MAINCLIENT_TYPE, r.p_main_type) END,
                p_portfolio               = CASE r.p_role WHEN 'C' THEN IIF(f.cre_end = 1, ec.crm_portfolio, r.p_portfolio)
                                                          WHEN 'D' THEN IIF(f.deb_end = 1, ed.crm_portfolio, r.p_portfolio) END
            FROM #r_it AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type
            CROSS APPLY (SELECT deb_end = IIF(r.p_role = 'D' AND NOT (ISNULL(md.OBA_MAINCLIENT_TYPE_CODE, '103') <> '103'
                                                                       AND md.OBA_MAINCLIENT_TYPE IS NOT NULL), 0, 1),
                                cre_end = IIF(r.p_role = 'C' AND NOT (ISNULL(mc.OBA_MAINCLIENT_TYPE_CODE, '103') <> '103'
                                                                       AND mc.OBA_MAINCLIENT_TYPE IS NOT NULL), 0, 1)) AS f;
        END;

        -- filters of the summary reports, on the primary customer, as at the transaction or the end of the period
        DELETE FROM #r_it
        WHERE NOT (    (@MainClientTypes IS NULL OR ISNULL(p_main_type, N'Not assigned') IN (SELECT s.value FROM STRING_SPLIT(@MainClientTypes, '|') AS s))
                   AND (@PortfolioTypes  IS NULL OR CASE WHEN p_portfolio IN (N'BCRM', N'BKAM') THEN p_portfolio ELSE N'OTHER' END
                                                    IN (SELECT s.value FROM STRING_SPLIT(@PortfolioTypes, '|') AS s)));

        ALTER TABLE #r_it DROP COLUMN k_deb, k_cre, p_role, p_main_type, p_portfolio;
        SELECT * FROM #r_it;
        RETURN;
    END;

    IF @Dataset = 'MAIN' AND @Report IN ('STANDING_ORDER', 'DIRECT_DEBIT')
    BEGIN
        SELECT
            a.input_dt                                             AS Input_Date,
            a.book_dt                                               AS Book_Date,
            a.trx_subtype                                            AS Transaction_Type_Name,
            a.trx_detailed_type                                      AS Transaction_Subtype_Name,
            a.trx_branch_id                                          AS Transaction_Branch_ID,
            a.trx_amount                                             AS Transaction_Amount,
            a.trx_currency_code                                            AS Transaction_Currency,
            a.trx_amount_all_eod                                         AS Transaction_Amount_ALL,
            a.trx_amount_eur                                 AS Transaction_Amount_EUR,
            isnull(a.commission_fee, '0.00')                        AS Commission_Amount,
            CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency,
            isnull(a.commission_fee_all, '0.00')                    AS Commission_Amount_ALL,
            a.debit_acc_branch_id as Debit_Account_Branch,
            a.debit_account_id as Debit_Account_ID,
            a.debit_ccy_code    as Debit_Account_Currency,   -- FIX: was a.credit_ccy_code (the credit side's currency)
            a.debit_amount as Debit_Amount,
            a.debit_customer_id  as Debit_Customer_ID,
            a.debit_customer_name as Debit_Customer_Name,
            a.debit_oba_mainclient_type as Debit_Customer_Main_type,
            a.debit_oba_client_type as Debit_Customer_Type,
            a.crm_managing_id_deb as Debit_CRM_Code,
            a.debit_crm_managing_name as Debit_CRM_Name,
            a.credit_acc_branch_id as Credit_Account_Branch,
            a.credit_account_id as Credit_Account_ID,
            a.credit_ccy_code   as Credit_Account_Currency,
            a.credit_amount as Credit_Amount,
            a.credit_customer_id  as Credit_Customer_ID,
            a.credit_customer_name as Credit_Customer_Name,
            a.credit_oba_mainclient_type as Credit_Customer_Main_type,
            a.credit_oba_client_type as credit_Customer_Type,
            a.crm_managing_id_cred as Credit_CRM_Code,
            a.credit_crm_managing_name AS Credit_CRM_NAME,
            a.trx_id AS Transaction_id,
            a.debit_customer_key  AS k_deb,
            a.credit_customer_key AS k_cre
        INTO #r_sodd
        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'AUTOMATIC'
          AND ((@Report = 'STANDING_ORDER' AND a.trx_detailed_type_code = 'SO')
            OR (@Report = 'DIRECT_DEBIT'   AND a.trx_detailed_type_code = 'UP'))
          AND a.client_activity = '1'
           AND a.client_initiated = '1'
        and a.book_dt between @BookDateFrom and @BookDateTo
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_sodd UNION SELECT k_cre FROM #r_sodd) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_CRM_Code            = ed.crm_code,
                Debit_CRM_Name            = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_CRM_Code           = ec.crm_code,
                Credit_CRM_NAME           = ec.crm_name
            FROM #r_sodd AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_sodd DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_sodd;
        RETURN;
    END;

    /*-- ATM: Customer ATM Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'ATM'
    BEGIN
        SELECT
              a.input_dt                                                                 AS Input_Date
             ,a.book_dt                                                                  AS Book_Date
             ,CASE WHEN a.is_us_on_us = 1 THEN 'Yes'
                   WHEN a.is_others_on_us = 1 THEN 'Yes' ELSE 'No' END                   AS On_Us_Indicator
             ,a.trx_subtype                                                              AS Transaction_Type_Name
             ,a.trx_detailed_type                                                        AS Transaction_Subtype_Name
             ,a.trx_amount                                                               AS Transaction_Amount
             ,a.trx_currency_code                                                                AS Transaction_Currency
             ,a.trx_amount_all_eod                                                           AS Transaction_Amount_ALL
             ,a.trx_amount_eur                                                          AS Transaction_Amount_EUR
             ,ISNULL(a.commission_fee, 0.00)                                            AS Commission_Amount
             , CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
             ,ISNULL(a.commission_fee_all, 0.00)                                       AS Commission_Amount_ALL
             ,leg.Account_Branch                                                        AS Account_Branch
             ,leg.Account_Ccy_Code                                                      AS Account_Currency
             ,leg.Account_ID                                                            AS Account_ID
             ,ISNULL(leg.Settlement_Amount, a.trx_amount)                               AS Settlement_Amount
             ,leg.Customer_ID                                                           AS Customer_ID
             ,leg.customer_name                                                          AS Customer_Name
             ,m.OBA_MAINCLIENT_TYPE                                                     AS OBA_MAINCLIENT_TYPE
             ,m.oba_client_type                                                         AS OBA_Customer_Type
             ,leg.crm_managing_id                                                        AS crm_managing_id
             ,leg.crm_managing_name                                                     AS crm_managing_name
             ,a.trx_id                                                                  AS Transaction_id
             ,CASE WHEN a.is_us_on_us = 1 OR a.is_others_on_us = 1
                   THEN a.card_terminal_id ELSE NULL END                                     AS ATM_id
             ,CASE WHEN a.is_us_on_us = 1 OR a.is_others_on_us = 1
                   THEN a.atm_cash_gl_account ELSE NULL END                                AS ATM_Gl_account
             ,a.atm_terminal_address AS terminal_address   -- the RDL field is terminal_address
             ,case when a.is_others_on_us=1 then 'Other On US'
                   when  a.is_us_on_us=1 then 'Us on Us'
                   else 'Us on Others' end as Issuer_Acquirer_Relationship

         FROM rpt.vw_fact_daily_trx_Secured a
         CROSS APPLY (VALUES (
             CASE WHEN a.is_others_on_us = 1 then null
                  when a.primary_cl_key =a.debit_customer_key THEN a.debit_acc_branch_id ELSE a.credit_acc_branch_id END,

             CASE WHEN a.is_others_on_us = 1 then null
                  WHEN a.primary_cl_key =a.debit_customer_key THEN a.debit_account_id     ELSE a.credit_account_id     END,

             CASE WHEN a.is_others_on_us = 1 then null
                  WHEN a.primary_cl_key =a.debit_customer_key THEN CASE WHEN a.debit_ccy  IS NOT NULL THEN a.debit_ccy_code  ELSE a.trx_currency_code END
                                        ELSE CASE WHEN a.credit_ccy IS NOT NULL THEN a.credit_ccy_code ELSE a.trx_currency_code END END,
             CASE WHEN a.is_others_on_us = 1 then null
                  WHEN a.primary_cl_key =a.debit_customer_key THEN a.debit_amount         ELSE a.credit_amount         END,

             CASE WHEN a.primary_cl_key =a.debit_customer_key THEN a.debit_customer_id    ELSE a.credit_customer_id    END,
             CASE WHEN a.primary_cl_key =a.debit_customer_key THEN a.debit_customer_name   ELSE a.credit_customer_name   END,
             CASE WHEN a.primary_cl_key =a.debit_customer_key THEN a.id_cl_deb   ELSE a.id_cl_cr   END,
             CASE WHEN a.primary_cl_key =a.debit_customer_key THEN a.crm_managing_id_deb   ELSE a.crm_managing_id_cred   END,
             CASE WHEN a.primary_cl_key =a.debit_customer_key THEN a.debit_crm_managing_name ELSE a.credit_crm_managing_name END
         )) leg (Account_Branch, Account_ID, Account_Ccy_Code, Settlement_Amount, Customer_ID, Customer_Name, Customer_ID_Type, crm_managing_id, crm_managing_name )

         LEFT JOIN ref.DimMappClient m
             ON m.id = leg.Customer_ID_Type

         WHERE a.trx_status = 'V'
             AND a.trx_channel = 'ATM'
         AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        AND (CASE WHEN a.is_us_on_us = 1 THEN 'Yes'
                 WHEN a.is_others_on_us = 1 THEN 'Yes' ELSE 'No' END) IN (SELECT s.value FROM STRING_SPLIT(@OnUs, '|') AS s)
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- BRANCH: Customer Branch Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'BRANCH'
    BEGIN
        -- the chosen branches and input users, split once into temp tables that take the view's own
        -- column type (SELECT TOP (0) ... INTO): real row counts for the optimizer, like-for-like compares
        SELECT TOP (0) a.trx_branch_id INTO #br_main FROM rpt.vw_fact_daily_trx_Secured AS a;
        INSERT INTO #br_main (trx_branch_id)
        SELECT s.value FROM STRING_SPLIT(@Branches, '|') AS s;

        SELECT TOP (0) a.input_user_name INTO #iu_main FROM rpt.vw_fact_daily_trx_Secured AS a;
        INSERT INTO #iu_main (input_user_name)
        SELECT s.value FROM STRING_SPLIT(@InputUsers, '|') AS s;

        -- only the columns the report shows
        SELECT
                a.initial_dts                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_branch_id                                                         AS Transaction_Branch_ID
               ,a.trx_branch_name                                                      AS Transaction_Branch_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                             AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                        AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               , CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END    AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.trx_id                                                                AS Transaction_id
               ,a.input_user_id
               ,a.input_user_name                               AS input_user_name
               ,a.trx_desc                                                             AS Transaction_Description

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'BRANCH'
          AND a.client_activity = '1'
          and a.client_initiated='1'
          and a.trx_detailed_type_code<>'CPC'
          and (a.debit_customer_id <> '010557227' or a.credit_customer_id <> '010557227')
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
          AND a.trx_branch_id   IN (SELECT b.trx_branch_id   FROM #br_main AS b) AND a.trx_branch_id <> '001'
          AND a.input_user_name IN (SELECT u.input_user_name FROM #iu_main AS u)
        -- ORDER BY Input_Date, Transaction_id    -- optional: a fixed row order (today it is whatever the plan gives)
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- EBANKING: Customer E-Banking Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'EBANKING'
    BEGIN
        SELECT
                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                        AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               , CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END     AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_amount                                                          AS Debit_Amount
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_acc_branch_id                                                   AS Debit_Account_Branch
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                  AS Debit_crm_managing_name
               ,a.credit_acc_branch_id                                                  AS credit_acc_branch_id
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_amount                                                         AS Credit_Amount
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                 AS Credit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.trx_desc                                                           AS Transaction_Description
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
        INTO #r_eb

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
            AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
            AND  a.trx_channel = 'E-BANKING'

            AND (@Subtypes      IS NULL OR a.trx_subtype       IN (SELECT s.value FROM STRING_SPLIT(@Subtypes, '|') AS s))   -- FIX: was b. (no alias b in this query)
            
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_eb UNION SELECT k_cre FROM #r_eb) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id     = ed.crm_code,
                Debit_crm_managing_name   = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_crm_managing_id    = ec.crm_code,
                Credit_crm_managing_name  = ec.crm_name
            FROM #r_eb AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_eb DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_eb;
        RETURN;
    END;

    /*-- MT101: Customer MT101 Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'MT101'
    BEGIN
        SELECT

                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                        AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                  AS Debit_crm_managing_name
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                  AS Credit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
        INTO #r_mt

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'MT101'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
            AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
            AND  a.trx_subtype IN (SELECT s.value FROM STRING_SPLIT(@Subtypes, '|') AS s)
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_mt UNION SELECT k_cre FROM #r_mt) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id     = ed.crm_code,
                Debit_crm_managing_name   = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_crm_managing_id    = ec.crm_code,
                Credit_crm_managing_name  = ec.crm_name
            FROM #r_mt AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_mt DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_mt;
        RETURN;
    END;

    /*-- POS: Customer POS Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'POS'
    BEGIN
        SELECT

                a.input_dt                                                                             AS Input_Date
               ,a.book_dt                                                                              AS Book_Date
               ,CASE WHEN a.is_us_on_us = 1 THEN 'Yes'
                     WHEN a.is_others_on_us = 1 THEN 'Yes'  ELSE 'No' END                              AS On_US_Indicator
               ,a.trx_subtype                                                                          AS Transaction_Type_Name
               ,a.trx_detailed_type                                                                    AS Transaction_Subtype_Name
               ,a.trx_amount                                                                           AS Transaction_Amount
               ,a.trx_currency_code                                                                            AS Transaction_Currency
               ,a.trx_amount_all_eod                                                                       AS Transaction_Amount_ALL
               ,a.trx_amount_eur                                        AS Transaction_Amount_EUR
               ,ISNULL(a.commission_fee,'0.00')                                                       AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END                  AS Commission_Currency
               ,ISNULL(a.commission_fee_all,'0.00')                                                   AS Commission_Amount_ALL
               ,case when a.[primary_client] = a.[credit_customer_id] then 'Credit Customer' else 'Debit Customer' end AS Commission_Charged_To
               ,a.debit_account_id                                                                     AS Debit_Account_ID
               ,a.debit_ccy_code                                                                            AS Debit_Currency
               ,a.debit_amount                                                                         AS Debit_Amount
               ,a.debit_customer_id                                                                    AS Debit_Customer_ID
               ,a.debit_customer_name                                                                  AS Debit_Customer_Name   -- FIX: was a.debit_customer_id
               ,a.credit_account_id                                                                    AS Credit_Account_ID
               ,a.credit_ccy_code                                                                            AS Credit_Currency
               ,a.credit_amount                                                                        AS Credit_Amount
               ,a.credit_customer_id                                                                   AS Credit_Customer_ID
               ,a.credit_customer_name                                                                 AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                                 AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                                     AS Credit_Customer_Type
               ,a.crm_managing_id_cred                                                                 AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                                 AS Credit_crm_managing_name
               ,a.trx_id                                                                               AS Transaction_id
               ,CASE WHEN a.is_us_on_us = 1 OR a.is_others_on_us = 1 THEN a.pos_terminal_id  ELSE NULL END AS POS_Id
               ,a.merchant_dba_name                                                                   AS Merchant_Name
        ,case when a.is_us_on_us=1 then 'ON US'
        when a.is_us_on_others=1 then 'ON US'
        else 'OFF US' END AS  ISSUER

        ,a.card_brand

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'POS'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
            AND a.trx_detailed_type_code <> 'PPM'
            AND a.book_dt >= @BookDateFrom
            AND a.book_dt < DATEADD(DAY, 1, @BookDateTo)
            AND (CASE WHEN a.is_us_on_us = 1 THEN 'Yes'
                     WHEN a.is_others_on_us = 1 THEN 'Yes'  ELSE 'No' END) IN (SELECT s.value FROM STRING_SPLIT(@OnUs, '|') AS s)
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- POS_ECOMMERCE: Customer POS E-COMMERCE Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'POS_ECOMMERCE'
    BEGIN
        SELECT

                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                       AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_amount                                                          AS Debit_Amount
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                  AS Debit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.trx_desc                                                            as Transaction_Desc
               ,a.debit_customer_key                                                   AS k_deb
        INTO #r_pe

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'POS/INTERNET'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
            AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_pe) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type      = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id    = ed.crm_code,
                Debit_crm_managing_name  = ed.crm_name
            FROM #r_pe AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type;
        END;

        ALTER TABLE #r_pe DROP COLUMN k_deb;
        SELECT * FROM #r_pe;
        RETURN;
    END;

    /*-- SMART_CASH: Customer SMART CASH MACHINE Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'SMART_CASH'
    BEGIN
        SELECT
                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                                                AS Transaction_Amount_EUR
			   ,a.trx_branch_id
			   ,a.trx_branch_name
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               , CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_account_id                                                      AS Debit_Account_ID
			   ,a.debit_acc_branch_name
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                   AS Debit_crm_managing_name   -- FIX: was a.credit_crm_managing_name
               ,a.credit_acc_branch_id
			   ,a.credit_acc_branch_name
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                 AS Credit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.trx_desc                                                            as Transaction_description
               ,a.rfid_card_number
               ,a.rfid_card_user
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
        INTO #r_sc

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'SMART CASH MACHINE'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
           AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_sc UNION SELECT k_cre FROM #r_sc) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id     = ed.crm_code,
                Debit_crm_managing_name   = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_crm_managing_id    = ec.crm_code,
                Credit_crm_managing_name  = ec.crm_name
            FROM #r_sc AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_sc DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_sc;
        RETURN;
    END;

    /*-- SWIFT: Customer SWIFT Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'SWIFT'
    BEGIN
        SELECT

                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                        AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               , CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency   -- commission_ccy = currency code (commission_ccy_code is the numeric code)
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                 AS Debit_crm_managing_name
               ,a.credit_account_id                                                     AS Credit_Account_ID
               ,a.credit_ccy_code                                                             AS Credit_Account_Currency
               ,a.credit_customer_id                                                    AS Credit_Customer_ID
               ,a.credit_customer_name                                                  AS Credit_Customer_Name
               ,a.credit_oba_mainclient_type                                                  AS Credit_Customer_Main_type
               ,a.credit_oba_client_type                                                      AS credit_Customer_Type
               ,a.crm_managing_id_cred                                                  AS Credit_crm_managing_id
               ,a.credit_crm_managing_name                                  AS Credit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
                 ,a.trx_desc                                                            AS Transaction_Description   -- the RDL's DataField is Transaction_Description
               ,a.debit_customer_key                                                   AS k_deb
               ,a.credit_customer_key                                                  AS k_cre
        INTO #r_sw
        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'SWIFT'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
            AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
            AND ISNULL(a.trx_detailed_type, N'(Blank)') IN (SELECT s.value FROM STRING_SPLIT(@DetailedTypes, '|') AS s)
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_sw UNION SELECT k_cre FROM #r_sw) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type  = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type       = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id     = ed.crm_code,
                Debit_crm_managing_name   = ed.crm_name,
                Credit_Customer_Main_type = mc.OBA_MAINCLIENT_TYPE,
                credit_Customer_Type      = mc.OBA_CLIENT_TYPE,
                Credit_crm_managing_id    = ec.crm_code,
                Credit_crm_managing_name  = ec.crm_name
            FROM #r_sw AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type
            LEFT JOIN #client_as_at AS ec ON ec.customer_key = r.k_cre
            LEFT JOIN #dmc          AS mc ON mc.id = ec.client_id_type;
        END;

        ALTER TABLE #r_sw DROP COLUMN k_deb, k_cre;
        SELECT * FROM #r_sw;
        RETURN;
    END;

    /*-- ECOMMERCE: Customer E-COMMERCE Transactions Detailed --*/
    IF @Dataset = 'MAIN' AND @Report = 'ECOMMERCE'
    BEGIN
        SELECT

                a.input_dt                                                              AS Input_Date
               ,a.book_dt                                                               AS Book_Date
               ,a.trx_subtype                                                           AS Transaction_Type_Name
               ,a.trx_detailed_type                                                     AS Transaction_Subtype_Name
               ,a.trx_amount                                                            AS Transaction_Amount
               ,a.trx_currency_code                                                              AS Transaction_Currency
               ,a.trx_amount_all_eod                                                        AS Transaction_Amount_ALL
               ,a.trx_amount_eur                        AS Transaction_Amount_EUR
               ,isnull(a.commission_fee,'0.00')                                        AS Commission_Amount
               ,CASE WHEN a.commission_fee IS NULL OR a.commission_fee = 0.00 THEN a.trx_currency_code  ELSE a.commission_ccy END AS Commission_Currency
               ,isnull(a.commission_fee_all,'0.00')                                    AS Commission_Amount_ALL
               ,a.debit_account_id                                                      AS Debit_Account_ID
               ,a.debit_amount                                                          AS Debit_Amount
               ,a.debit_ccy_code                                                             AS Debit_Account_Currency
               ,a.debit_customer_id                                                     AS Debit_Customer_ID
               ,a.debit_customer_name                                                   AS Debit_Customer_Name
               ,a.debit_oba_mainclient_type                                                   AS Debit_Customer_Main_type
               ,a.debit_oba_client_type                                                       AS Debit_Customer_Type
               ,a.crm_managing_id_deb                                                   AS Debit_crm_managing_id
               ,a.debit_crm_managing_name                                 AS Debit_crm_managing_name
               ,a.trx_id                                                                AS Transaction_id
               ,a.trx_desc
               ,a.debit_customer_key                                                   AS k_deb
        INTO #r_ec

        FROM rpt.vw_fact_daily_trx_Secured a

        WHERE a.trx_status = 'V'
            AND a.trx_channel = 'INTERNET'
            AND a.client_activity = '1'
            AND a.client_initiated = '1'
        AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);

        IF @ClientView = 'END'
        BEGIN
            INSERT INTO #client_as_at (customer_key)
            SELECT DISTINCT x.k FROM (SELECT k = k_deb FROM #r_ec) AS x WHERE x.k IS NOT NULL;

            EXEC rep.usp_client_as_at @as_at = @as_at;

            UPDATE r
            SET Debit_Customer_Main_type = md.OBA_MAINCLIENT_TYPE,
                Debit_Customer_Type      = md.OBA_CLIENT_TYPE,
                Debit_crm_managing_id    = ed.crm_code,
                Debit_crm_managing_name  = ed.crm_name
            FROM #r_ec AS r
            LEFT JOIN #client_as_at AS ed ON ed.customer_key = r.k_deb
            LEFT JOIN #dmc          AS md ON md.id = ed.client_id_type;
        END;

        ALTER TABLE #r_ec DROP COLUMN k_deb;
        SELECT * FROM #r_ec;
        RETURN;
    END;

    /*==========================================================================
      DROP-DOWN LISTS (@Dataset <> 'MAIN'): report parameters whose available
      values come from the secured view, so they need the viewer's identity too
    ==========================================================================*/

    /*-- ATM / LIST_ONUS: dataset 'DataSet1' in Customer_ATM_Transactions_Detailed --*/
    IF @Report = 'ATM' AND @Dataset = 'LIST_ONUS'
    BEGIN
        SELECT DISTINCT
            CASE WHEN a.is_us_on_us = 1 THEN 'Yes'
                 WHEN a.is_others_on_us = 1 THEN 'Yes'
                 ELSE 'No' END                                 AS On_Us_Indicator
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'ATM'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- INTERNAL_TRANSFER / LIST_SUBTYPE: the transaction types of the report, from the RID (same scope
         as the report: Internal Transfer, client activity, sub type not BINT / LON / DEV) --*/
    IF @Report = 'INTERNAL_TRANSFER' AND @Dataset = 'LIST_SUBTYPE'
    BEGIN
        SELECT DISTINCT
            r.trx_subtype                                      AS Transaction_Type_Name
        FROM ref.trx_type_rid AS r
        WHERE r.trx_type_code = 'INTT'
          AND r.client_activity = 1
          AND r.trx_subtype_code NOT IN ('BINT', 'LON', 'DEV')
          AND r.trx_subtype IS NOT NULL
        ORDER BY Transaction_Type_Name;
        RETURN;
    END;

    /*-- INTERNAL_TRANSFER / LIST_MAINCLIENT_TYPE: same list as rep.usp_rpt_trx_summary --*/
    IF @Report = 'INTERNAL_TRANSFER' AND @Dataset = 'LIST_MAINCLIENT_TYPE'
    BEGIN
        SELECT Main_Client_Type
        FROM (SELECT DISTINCT Main_Client_Type = OBA_MAINCLIENT_TYPE FROM ref.DimMappClient
              WHERE ISNULL(OBA_MAINCLIENT_TYPE_CODE, '') <> '103'     -- no row shows a non-customer, and a
                AND OBA_MAINCLIENT_TYPE IS NOT NULL) AS x             -- customer always has a main type: not offered
        ORDER BY Main_Client_Type;
        RETURN;
    END;

    IF @Report = 'OUTGOING' AND @Dataset = 'LIST_DETAILED_TYPE'
    BEGIN
        SELECT DISTINCT
            ISNULL(a.trx_detailed_type, N'(Blank)')            AS Transaction_Detailedtype_Name
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.client_activity = 1
          AND a.client_initiated = 1
          AND a.trx_subtype_code = 'OUT'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        ORDER BY Transaction_Detailedtype_Name
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- OUTGOING / LIST_CHANNEL: 'Channel' drop-down of Outgoing Transactions Detailed               -- ADDED --*/
    IF @Report = 'OUTGOING' AND @Dataset = 'LIST_CHANNEL'
    BEGIN
        SELECT DISTINCT
            ISNULL(a.trx_channel, N'(Blank)')                  AS Transaction_Channel
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.client_activity = 1
          AND a.client_initiated = 1
          AND a.trx_subtype_code = 'OUT'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        ORDER BY Transaction_Channel
        OPTION (RECOMPILE);
        RETURN;
    END;

    IF @Report = 'INCOMING' AND @Dataset = 'LIST_DETAILED_TYPE'
    BEGIN
        SELECT DISTINCT
            ISNULL(a.trx_detailed_type, N'(Blank)')            AS Transaction_Detailedtype_Name
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.client_activity = '1'
          AND a.client_initiated = '1'
          AND a.trx_subtype_code = 'INC'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        ORDER BY Transaction_Detailedtype_Name
        OPTION (RECOMPILE);
        RETURN;
    END;

    IF @Report = 'BRANCH' AND @Dataset = 'LIST_BRANCH'
    BEGIN
        SELECT
            a.trx_branch_id                                    AS Branch_ID,
            MAX(a.trx_branch_name)                             AS Branch_Name,
            CONCAT(a.trx_branch_id, ' - ', MAX(a.trx_branch_name)) AS Branch_Label
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'BRANCH'
          AND a.client_activity = '1'
          and a.client_initiated='1'
          and a.trx_detailed_type_code<>'CPC'
          and (a.debit_customer_id <> '010557227' or a.credit_customer_id <> '010557227')
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
          AND a.trx_branch_id <> '001'      -- as in the report
        GROUP BY a.trx_branch_id
        ORDER BY a.trx_branch_id
        OPTION (RECOMPILE);
        RETURN;
    END;

    IF @Report = 'BRANCH' AND @Dataset = 'LIST_INPUT_USER'
    BEGIN
        -- the chosen branches in a temp table of the view's column type (as in BRANCH / MAIN)
        SELECT TOP (0) a.trx_branch_id INTO #br_list FROM rpt.vw_fact_daily_trx_Secured AS a;
        INSERT INTO #br_list (trx_branch_id)
        SELECT s.value FROM STRING_SPLIT(@Branches, '|') AS s;

        SELECT DISTINCT
            a.input_user_name                                  AS Input_User_Name
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'BRANCH'
          AND a.client_activity = '1'
          and a.client_initiated='1'
          and a.trx_detailed_type_code<>'CPC'
          and (a.debit_customer_id <> '010557227' or a.credit_customer_id <> '010557227')
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
          AND a.trx_branch_id IN (SELECT b.trx_branch_id FROM #br_list AS b)
          AND a.trx_branch_id <> '001'      -- as in the report
        ORDER BY Input_User_Name
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- EBANKING / LIST_SUBTYPE: dataset 'Type' in Customer_E-Banking_Transactions_Detailed --*/
    IF @Report = 'EBANKING' AND @Dataset = 'LIST_SUBTYPE'
    BEGIN
        SELECT DISTINCT
            a.trx_subtype                                      AS Transaction_Type_Name
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'E-BANKING'
          AND a.client_activity = '1'
          and a.client_initiated= '1'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);
        RETURN;
    END;

    /*-- SWIFT / LIST_DETAILED_TYPE: dataset 'DataSet1' in Customer_SWIFT_Transactions_Detailed --*/
    IF @Report = 'SWIFT' AND @Dataset = 'LIST_DETAILED_TYPE'
    BEGIN
        SELECT DISTINCT
            ISNULL(a.trx_detailed_type, N'(Blank)')            AS Transaction_Type_Name
        FROM rpt.vw_fact_daily_trx_Secured a
        WHERE a.trx_status = 'V'
          AND a.trx_channel = 'SWIFT'
          AND a.client_activity = '1'
          and a.client_initiated= '1'
          AND a.book_dt BETWEEN @BookDateFrom AND @BookDateTo
        OPTION (RECOMPILE);
        RETURN;
    END;

END;

GO
--#END [tst].[usp_rpt_trx_detailed]

--#BEGIN [rep].[usp_rpt_trx_analysis] | SQL_STORED_PROCEDURE | modified 2026-11-19 15:45:55 | chars 3072 | sha256 E20827DC63F0A18C247550AFD5E6096D328AD23203AF05C4538D99E0BC852048
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


/* =====================================================================================
   Old name, kept only while reports still call it: forwards to rep.usp_rpt_trx_summary.
   Find reports that still use it (ReportServer catalog), then drop it:
       SELECT c.[Path] FROM ReportServer.dbo.[Catalog] AS c
       WHERE c.[Type] = 2 AND CONVERT(varchar(max), CONVERT(varbinary(max), c.Content)) LIKE '%usp_rpt_trx_analysis%';
       -- DROP PROCEDURE rep.usp_rpt_trx_analysis;
   ===================================================================================== */
CREATE   PROCEDURE rep.usp_rpt_trx_analysis
    @dataset              varchar(30),
    @period_type          varchar(10)    = 'YTD',
    @year                 int            = NULL,
    @month                int            = NULL,
    @quarter              int            = NULL,
    @month_key            int            = NULL,
    @date_from            date           = NULL,
    @date_to              date           = NULL,
    @compare              varchar(10)    = 'PY',
    @time_grain           varchar(10)    = 'MONTH',
    @group1               varchar(30)    = 'SUBTYPE',
    @group2               varchar(30)    = 'NONE',
    @group3               varchar(30)    = 'NONE',
    @trx_types            nvarchar(4000) = N'Internal Transfer',
    @family_subtypes      nvarchar(4000) = NULL,
    @subtypes             nvarchar(max)  = NULL,
    @main_client_types    nvarchar(4000) = NULL,
    @portfolio_types      nvarchar(4000) = NULL,
    @customer_id          nvarchar(50)   = NULL,
    @customer_name        nvarchar(200)  = NULL,
    @client_view          varchar(10)    = 'TRX',
    @side                 char(1)        = 'P',
    @trx_status           nvarchar(20)   = N'V',
    @exclude_own_accounts bit            = 0,
    @band_ccy             char(3)        = 'EUR',
    @band_size            decimal(19,2)  = NULL,
    @band_count           int            = 3,
    @top_n                int            = 0,
    @ssrs_user_name       nvarchar(256)  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @report varchar(30) = CASE WHEN @trx_types = N'Internal Transfer' THEN 'INTERNAL_TRANSFER' END;
    EXEC rep.usp_rpt_trx_summary
        @dataset = @dataset, @period_type = @period_type, @year = @year, @month = @month, @quarter = @quarter,
        @month_key = @month_key, @date_from = @date_from, @date_to = @date_to, @compare = @compare,
        @time_grain = @time_grain, @group1 = @group1, @group2 = @group2, @group3 = @group3, @trx_types = @trx_types,
        @family_subtypes = @family_subtypes, @subtypes = @subtypes, @main_client_types = @main_client_types,
        @portfolio_types = @portfolio_types, @customer_id = @customer_id, @customer_name = @customer_name,
        @client_view = @client_view, @side = @side, @trx_status = @trx_status,
        @exclude_own_accounts = @exclude_own_accounts, @band_ccy = @band_ccy, @band_size = @band_size,
        @band_count = @band_count, @top_n = @top_n,
        @report = @report,
        @ssrs_user_name = @ssrs_user_name;
END;

GO
--#END [rep].[usp_rpt_trx_analysis]
-- END OF FILE 06_report_procedures.sql
--?>