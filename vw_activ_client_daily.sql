USE [DataHub]
GO

/****** Object:  View [rpt].[vw_activ_client_daily]    Script Date: 12/09/2026 09:05:07 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO


CREATE OR ALTER VIEW [rpt].[vw_activ_client_daily] AS 
SELECT   a.NRP
        ,a.NRP_DELTA
		,dmc.OBA_SUBCLIENT_TYPE_code
		,CASE brn.record_status
			WHEN 'C' THEN brn.transferred_branch_code
			ELSE brn.branch_code
		 END AS DEGA_CODE
		,a.DEGA_CODE AS DEGA_CODE_ORIG
		,CASE brn.record_status
			WHEN 'C' THEN brn.transferred_branch_name
			ELSE brn.branch_name
		 END AS DEGA_NAME
		,CASE brn.record_status
			WHEN 'C' THEN brn1.region_code
			ELSE brn.region_code
		 END AS RegionId
		,CASE brn.record_status
			WHEN 'C' THEN brn1.region_name
			ELSE brn.region_name
		 END AS Region
		,a.CRM_CODE
		,a.DEGA_CRM
		,concat(du.first_name,' ', du.last_name) AS CRM_NAME
		,a.EMRI
		,a.DT_HAPJE
		,a.CLIENT_CATEGORY
		,a.SEGMENTI
		,a.TIPI_KLIENTIT
		,a.CUSTOMER_CATEGORY
		,a.CEL
		,a.PROFESIONI
		,a.GJINIA
		,a.STATUS
		,a.ARSIMI
		,a.AKTIVITETI
		,a.BURIM_ARDHURAVE
		,a.DATELINDJA
		,a.MOSHA
		,a.VENDELINDJA
		,a.TRANSACTION_1_MONTHS
		,a.TRANSACTION_6_MONTHS
		,a.TRANSACTION_6_MONTHS_CR
		,a.TRANSACTION_6_MONTHS_DR
		,a.CLI_INTERNAL_TRANSACTION_1_MONTHS
		,a.CLI_INTERNAL_TRANSACTION_6_MONTHS
		,a.POS_TRANSACTION
		,a.POS
		,a.LOAN_STATUS
		,a.LOANS_PERFORMING
		,a.TOT_LOAN_PRODUCTS
		,a.USED_OVD
		,a.UNUSED_OVD
		,a.LOANS
		,a.TOTAL_CARDS
		,a.CARD_STATUS
		,a.CARDS_PERFORMING
		,a.CARDS_USED_CREDIT
		,a.CARDS_UNUSED_CREDIT
		,a.AVG_AMOUNT_EUR
		,a.balanca_eur
		,a.total_deposits_products
		,a.CA
		,a.SA
		,a.TD
		,a.NR_LC_LG
		,a.CIF_STATUS
		,a.TOT_OPEN_PRODUCTS
		,a.K1_INDIVID
		,a.K2_INDIVID
		,a.K3_INDIVID
		,a.K1_VSB_PRO
		,a.K2_VSB_PRO
		,a.K3_VSB_PRO
		,a.K4_VSB_PRO
		,a.K1_BUSINESS
		,a.K2_BUSINESS
		,a.K3_BUSINESS
		,a.K4_BUSINESS
		,a.OBA_CLIENT_TYPE_CODE_L3
		,a.OBA_CLIENT_TYPE_L3
		,a.CUSTOMER_NO
		,a.F_RETAIL_CLIENT
		,a.F_KLIENTI_NON_RETAIL_PRO_VSB
		,a.F_KLIENTI_BUSINESS
		,a.F_KLIENTI_AKTIV_INDIVID
		,a.F_KLIENTI_AKTIV_PRO_VSB
		,a.F_KLIENTI_AKTIV_BUSINESS
		,a.MAX_TRN_DATE
		,a.nr_tranx
		,a.OBA_CLIENT_TYPE_CODE_L2
		,a.OBA_CLIENT_TYPE_L2
		,a.Branch_Name
		,a.OTP_CLIENT_BUSINESS_SEGMENT_CODE
		,a.OTP_CLIENT_BUSINESS_SEGMENT
		,a.NR_DEBIT_CARDS
		,a.rpt_date
		,a.CUSTOMER_CATEGORY_MAPPED
		,a.LAST_TRN_DT
		,a.ClientTypeId
        ,cust.customer_key as cl_key
		,du.flex_user_code as crm

FROM dbo.retail_pro_vsb_clients_his_flex AS a
LEFT JOIN rep.dim_customer AS cust
    ON cust.customer_id = a.NRP 
    AND a.rpt_date BETWEEN  cust.effective_from AND cust.effective_to
LEFT JOIN ref.DimMappClient dmc ON dmc.ID = cust.client_id_type
LEFT JOIN ref.user_rel r
	    ON r.old_id = a.CRM_CODE
LEFT JOIN rep.dim_user du
    ON du.flex_user_code = r.flex_user_code 
    AND a.rpt_date BETWEEN du.effective_from AND du.effective_to
LEFT JOIN ref.branches brn 
	ON a.DEGA_CODE = brn.branch_code
	AND a.rpt_date BETWEEN brn.effective_from AND brn.effective_to
JOIN ref.branches brn1 
	ON brn1.branch_code = brn.transferred_branch_code
	AND a.rpt_date BETWEEN brn1.effective_from AND brn1.effective_to
GO

