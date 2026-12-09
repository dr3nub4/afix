USE [DataHub]
GO

/****** Object:  View [rpt].[vw_daily_active_clients_Secured]    Script Date: 12/09/2026 15:59:13 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO


CREATE OR ALTER   VIEW [rpt].[vw_daily_active_clients_Secured]
AS
SELECT 
      CASE t.OBA_CLIENT_TYPE_CODE_L2
            WHEN '1010' THEN 'STAFF'
            WHEN '1009' THEN 'PRIVATE BANKING'
            ELSE t.[NRP]
       END AS NRP
	   ,t.NRP_DELTA
      ,CASE t.OBA_CLIENT_TYPE_CODE_L2
            WHEN '1010' THEN 'STAFF'
            WHEN '1009' THEN 'PRIVATE BANKING'
            ELSE t.[EMRI]
       END AS EMRI
	    ,t.TIPI_KLIENTIT
		,t.DEGA_CODE
		,t.Branch_Name
		,t.CRM_CODE
		,t.DEGA_CRM
		,t.CRM_NAME
		,t.DT_HAPJE
		,t.CLIENT_CATEGORY
		,t.SEGMENTI
		,t.CUSTOMER_CATEGORY
		,t.CEL
		,t.PROFESIONI
		,t.GJINIA
		,t.STATUS
		,t.ARSIMI
		,t.AKTIVITETI
		,t.BURIM_ARDHURAVE
		,t.DATELINDJA
		,t.MOSHA
		,t.VENDELINDJA
		,t.TRANSACTION_1_MONTHS
		,t.TRANSACTION_6_MONTHS
		,t.TRANSACTION_6_MONTHS_CR
		,t.TRANSACTION_6_MONTHS_DR
		,t.CLI_INTERNAL_TRANSACTION_1_MONTHS
		,t.CLI_INTERNAL_TRANSACTION_6_MONTHS
		,t.POS_TRANSACTION
		,t.POS
		,t.LOAN_STATUS
		,t.LOANS_PERFORMING
		,t.TOT_LOAN_PRODUCTS
		,t.USED_OVD
		,t.UNUSED_OVD
		,t.LOANS
		,t.TOTAL_CARDS
		,t.CARD_STATUS
		,t.CARDS_PERFORMING
		,t.CARDS_USED_CREDIT
		,t.CARDS_UNUSED_CREDIT
		,t.AVG_AMOUNT_EUR
		,t.balanca_eur
		,t.total_deposits_products
		,t.CA
		,t.SA
		,t.TD
		,t.NR_LC_LG
		,t.CIF_STATUS
		,t.TOT_OPEN_PRODUCTS
		,t.K1_INDIVID
		,t.K2_INDIVID
		,t.K3_INDIVID
		,t.K1_VSB_PRO
		,t.K2_VSB_PRO
		,t.K3_VSB_PRO
		,t.K4_VSB_PRO
		,t.K1_BUSINESS
		,t.K2_BUSINESS
		,t.K3_BUSINESS
		,t.K4_BUSINESS
		,t.OBA_CLIENT_TYPE_CODE_L3
		,t.OBA_CLIENT_TYPE_L3
		,t.CUSTOMER_NO
		,t.F_RETAIL_CLIENT
		,t.F_KLIENTI_NON_RETAIL_PRO_VSB
		,t.F_KLIENTI_BUSINESS
		,t.F_KLIENTI_AKTIV_INDIVID
		,t.F_KLIENTI_AKTIV_PRO_VSB
		,t.F_KLIENTI_AKTIV_BUSINESS
		,t.MAX_TRN_DATE
		,t.nr_tranx
		,t.OBA_CLIENT_TYPE_CODE_L2
		,t.OBA_CLIENT_TYPE_L2
		,t.OTP_CLIENT_BUSINESS_SEGMENT_CODE
		,t.OTP_CLIENT_BUSINESS_SEGMENT
		,t.NR_DEBIT_CARDS
		,t.rpt_date
		,t.CUSTOMER_CATEGORY_MAPPED
		,t.LAST_TRN_DT
		,t.ClientTypeId
        ,t.cl_key
FROM   [rpt].[vw_activ_client_daily] AS t 
CROSS  JOIN sec.fn_current_employee() AS me
JOIN   sec.user_access AS ua
       ON  ua.flex_user_code = me.flex_user_code
       AND ua.report_code    = 'RPT_CACT'
WHERE  ua.access_level = 'FULL'
   OR (ua.access_level = 'SCOPED' AND EXISTS (
        SELECT 1
        FROM   sec.user_rule_matrix AS m
        WHERE  m.flex_user_code = me.flex_user_code
          AND  m.report_code    = 'RPT_CACT'

          AND (m.customer_class_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.customer_class_member AS cm
                 WHERE  cm.customer_class_code = m.customer_class_code
                   AND  cm.customer_key = CAST(t.[cl_key] AS VARCHAR(50))))

          AND (m.customer_portfolio_scope IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.customer_portfolio AS cp
                 JOIN   sec.user_scope_value   AS sv
                        ON  sv.flex_user_code = me.flex_user_code
                        AND sv.report_code    = 'RPT_CACT'
                        AND sv.predicate_type = 'CUSTOMER_PORTFOLIO'
                        AND sv.predicate_code = m.customer_portfolio_scope
                        AND sv.member_value   = cp.owner_flex_user_code
                 WHERE  cp.customer_no = CAST(t.[cl_key] AS VARCHAR(50))))

          AND (m.portfolio_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_CACT'
                   AND  sv.predicate_type = 'PORTFOLIO_SCOPE'
                   AND  sv.predicate_code = m.portfolio_scope_code
                   AND  sv.member_value   = CAST(t.[CRM_CODE] AS VARCHAR(50))))

          AND m.input_user_scope_code IS NULL

          AND (m.branch_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_DEPOSITS'
                   AND  sv.predicate_type = 'BRANCH_SCOPE'
                   AND  sv.predicate_code = m.branch_scope_code
                   AND  sv.member_value   = CAST(t.[DEGA_CODE] AS VARCHAR(50))))
   ));

GO

