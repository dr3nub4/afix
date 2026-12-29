<?code --
-- FILE 05_views.sql | database DataHub | objects 18 | extracted 2026-12-29 10:10:56
USE [DataHub];
GO

--#BEGIN [dbo].[LoanInventoryView] | VIEW | modified 2026-12-09 10:35:26 | chars 7301 | sha256 A8DE1CBA24D47107E2CA0D1355E53E595398124972A5F33755AE1E7B8ADFEAC5
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO







CREATE VIEW [dbo].[LoanInventoryView] AS 

/* ---------- Loan_Inventory_Final_Upload ---------- */ 
SELECT  

        a.Region_Code
       ,a.Region
       ,a.Open_Branch_Code                                                                       
       ,a.Open_Branch                                                                            
       ,a.Crm_Branch_Code
       ,a.Crm_Branch
       ,a.Crm_Client_Code
       ,a.Crm_Client
       ,a.Client_ID
       ,a.Client
       ,a.Product_ID
       ,a.Product_Main_Type
       ,a.Product_Category
       ,a.Product_Code
       ,a.Product_Description
       ,b.OBA_DetailedProduct_Type
       ,b.Product_Code_Full                                                                       AS OTP_Product_Code_Name
       ,a.Reporting_Oba_Client_Type
       ,a.Oba_Main_Type_Code
       ,a.Oba_Main_Type
       ,a.Oba_Detailed_Client_Type_Code
       ,a.Oba_Detailed_Client_Type
       ,a.Activity_Code
       ,a.Activity_Sector
       ,a.Initial_Disb_Date
       ,a.Disb_Date
       ,a.Maturity_Date
       ,a.Currency_Code
       ,a.Currency
       ,a.Limit_Approved
       ,a.Disbursment_Amount
       ,a.Disbursment_Amount_ALL
       ,a.Principal
       ,a.Principal_ALL
       ,a.Total_Outstanding
       ,a.Total_Outstanding_ALL
       ,a.Group_Id
       ,a.Group_Name
       ,a.Total_Overdue
       ,a.Interest_Overdue
       ,a.Principal_Overdue
       ,a.Penalties
       ,a.Status_BOA_Flex_Detailed_Code
       ,a.Status_BOA_Code
       ,a.Status_BOA
       ,a.Provisions
       ,a.Provison_Amount
       ,a.Loan_Purpose
       ,a.Next_installement_date
       ,a.Days_Overdue
       ,a.Index_Code
       ,a.Rate_Base
       ,a.Spread
       ,a.Interest
       ,a.Hedged_Unhedged
       ,a.Restructured
       ,a.Linked_Collaterals_Value
       ,a.No_of_Linked_Collaterals
       ,a.Accrued_Interest
       ,a.Accrued_Interest_ALL
       ,a.Next_repricing_date
       ,a.Turnover
       ,a.Legal_Action
       ,a.Original_Account
       ,a.Old_Id
       ,a.Old_Account_Id_Ovd
       ,a.Principal_GL
       ,a.Accrued_Interest_GL
       ,a.rpt_date
       ,a.MINIMUM_INTERES_RATE
       ,a.Status_BOA_MONTHLY
       ,a.ID
       ,a.Upload_Date
       ,a.Unused_Amount
       ,a.Unused_Amount_ALL
       ,a.Future_Interest
       ,a.Future_Interest_ALL
       ,VAT
       ,VAT_ALL
       ,f.AvgLoanBalance
       ,f.AvgLoanBalanceAll
       ,f.AvgLoanBalanceEur
       ,o.MAX_TRN_DATE                                                                            AS last_interest_penalities_capitalization_date
	   ,DML.OBA_SUBCLIENT_TYPE_CODE
	   ,CUS.customer_key AS CUST_KEY
	   ,sl.lov_desc as SLL_flag
	   ,ac.dr_prod_ac as Repayment_Account
	    ,null as overlimit_start_date
	   ,null as overdue_start_date
	   ,null as overdue_date

FROM [dbo].[Loan_Inventory_Final_Upload] a
LEFT JOIN [ref].[DimMappLoans] b
  ON a.ID = b.ID
LEFT JOIN FtpLoansAvgBal f
  ON a.Product_ID = f.ProdID 
  AND a.rpt_date = f.RptDate
left join Syndicated_Loans sl on sl.account_number=a.Product_ID
left join Loan_Repayment_Account ac on ac.account_number=a.Product_ID
LEFT JOIN REP.dim_customer cus
ON a.Client_ID=cus.customer_id AND A.rpt_date BETWEEN CUS.effective_from AND CUS.effective_to
LEFT JOIN ref.DimMappClient  DML
on cus.client_id_type=DML.ID
LEFT JOIN COSTUMER_MAX_TRN_TOTAL_OBLIGATION o
  ON a.PRODUCT_ID = o.AC_NO 
  AND a.RPT_DATE = o.RPT_DATE
WHERE EXISTS (
  SELECT  1
  FROM ref.date d
  WHERE d.DateId = a.rpt_date
  AND d.IsEoMWorkDay = 1 ) 

UNION ALL

 /* ---------- Branch 2: Loan_Inventory_Final ---------- 
 - every non-EoM-work-day date 
 - EoM work days that are missing FROM Loan_Inventory_Final_Upload (fallback) */

SELECT  
        a.Region_Code
       ,a.Region
       ,a.Open_Branch_Code                                                                   
	   ,a.Open_Branch                                                                          
       ,a.Crm_Branch_Code
       ,a.Crm_Branch
       ,a.Crm_Client_Code
       ,a.Crm_Client
       ,a.Client_ID
       ,a.Client
       ,a.Product_ID
       ,a.Product_Main_Type
       ,a.Product_Category
       ,a.Product_Code
       ,a.Product_Description
       ,b.OBA_DetailedProduct_Type
       ,b.Product_Code_Full                                                                       AS OTP_Product_Code_Name
       ,a.Reporting_Oba_Client_Type
       ,a.Oba_Main_Type_Code
       ,a.Oba_Main_Type
       ,a.Oba_Detailed_Client_Type_Code
       ,a.Oba_Detailed_Client_Type
       ,a.Activity_Code
       ,a.Activity_Sector
       ,a.Initial_Disb_Date
       ,a.Disb_Date
       ,a.Maturity_Date
       ,a.Currency_Code
       ,a.Currency
       ,a.Limit_Approved
       ,a.Disbursment_Amount
       ,a.Disbursment_Amount_ALL
       ,a.Principal
       ,a.Principal_ALL
       ,a.Total_Outstanding
       ,a.Total_Outstanding_ALL
       ,a.Group_Id
       ,a.Group_Name
       ,a.Total_Overdue
       ,a.Interest_Overdue
       ,a.Principal_Overdue
       ,a.Penalties
       ,a.Contract_Status                                                                         AS Status_BOA_Flex_Detailed_Code
       ,a.Status_BOA_Code
       ,a.Status_BOA
       ,a.Provisions
       ,a.Provison_Amount
       ,a.Loan_Purpose
       ,a.Next_installement_date
       ,a.Days_Overdue
       ,a.Index_Code
       ,a.Rate_Base
       ,a.Spread
       ,a.Interest
       ,a.Hedged_Unhedged
       ,a.Restructured
       ,a.Linked_Collaterals_Value
       ,a.No_of_Linked_Collaterals
       ,a.Accrued_Interest
       ,a.Accrued_Interest_ALL
       ,a.Next_repricing_date
       ,a.Turnover
       ,a.Legal_Action
       ,a.Original_Account
       ,a.Old_Id
       ,a.Old_Account_Id_Ovd
       ,a.Principal_GL
       ,a.Accrued_Interest_GL
       ,a.rpt_date
       ,a.MINIMUM_INTERES_RATE
       ,a.Status_BOA_MONTHLY
       ,a.ID
       ,CONVERT(DATE,a.rpt_date,103)                                                              AS Upload_Date
       ,a.Unused_Amount
       ,a.Unused_Amount_ALL
       ,a.Future_Interest
       ,a.Future_Interest_ALL
       ,VAT
       ,VAT_ALL
       ,NULL                                                                                      AS AvgLoanBalance
       ,NULL                                                                                      AS AvgLoanBalanceAll
       ,NULL                                                                                      AS AvgLoanBalanceEur
       ,o.MAX_TRN_DATE                                                                            AS last_interest_penalities_capitalization_date
	   ,a.OBA_SUBCLIENT_TYPE_CODE
	   ,a.cust_key
	   ,a.SLL_flag
	   ,a.Repayment_Account
	   ,a.overlimit_start_date
	   ,a.overdue_start_date
	   ,a.overdue_date


FROM [dbo].[Loan_Inventory_Final] a
LEFT JOIN [ref].[DimMappLoans] b
  ON a.ID = b.ID

LEFT JOIN COSTUMER_MAX_TRN_TOTAL_OBLIGATION o
  ON a.PRODUCT_ID = o.AC_NO 
  AND a.RPT_DATE = o.RPT_DATE

WHERE a.rpt_date >= '2023-12-28'
AND (
-- not an EoM work day 
 NOT EXISTS (
    SELECT  1
    FROM ref.date d
    WHERE d.DateId = a.rpt_date
    AND d.IsEoMWorkDay = 1 )
-- EoM work day, but Upload has no data for it 
 OR NOT EXISTS (
    SELECT  1
    FROM [dbo].[Loan_Inventory_Final_Upload] u
    WHERE u.rpt_date = a.rpt_date ) ) 
    

GO
--#END [dbo].[LoanInventoryView]

--#BEGIN [rpt].[vw_activ_client_daily] | VIEW | modified 2026-11-24 16:28:55 | chars 2935 | sha256 5AFEE81A8C78174FBD8B36659AD6024AF4B7DCA9786F1A64D9C5238A3563FCD7
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO



CREATE VIEW [rpt].[vw_activ_client_daily] AS 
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
		,concat(du.first_name,' ', du.last_name) CRM_NAME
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
--#END [rpt].[vw_activ_client_daily]

--#BEGIN [rpt].[vw_dim_map_client] | VIEW | modified 2026-11-09 12:54:25 | chars 1263 | sha256 D2213C3BD979585ECAA33DDF0B39FAF2ABA227761B6971D75EB31041FF0E0ECB
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE VIEW [rpt].[vw_dim_map_client]
AS
SELECT
    c.customer_key,
    c.customer_id AS customer_no,
    dc.[ID],
    dc.[CBS_CUSTOMER_TYPE],
    dc.[CBS_CUSTOMER_TYPE_DESC],
    dc.[CBS_CUSTOMER_CATEGORY],
    dc.[CBS_CUSTOMER_CATEGORY_DESC],
    dc.[CBS_GROUP_SEGMENT_CODE],
    dc.[CBS_GROUP_SEGMENT_DESC],
    dc.[OBA_MAINCLIENT_TYPE_CODE],
    dc.[OBA_MAINCLIENT_TYPE],
    dc.[OBA_CLIENT_TYPE_CODE],
    dc.[OBA_CLIENT_TYPE],
    dc.[OBA_SUBCLIENT_TYPE_CODE],
    dc.[OBA_SUBCLIENT_TYPE],
    dc.[OBA_DETALIEDCLIENT_TYPE_CODE],
    dc.[OBA_DETALIEDCLIENT_TYPE],
    dc.[OBA_LINE_OF_BUSINESS_CODE],
    dc.[OBA_LINE_OF_BUSINESS],
    dc.[OTP_CLIENT_BASEL_SEGMENT_CODE],
    dc.[OTP_BASEL_SEGMENT_CODE],
    dc.[OTP_CLIENT_BASEL_SEGMENT],
    dc.[OTP_CLIENT_BUSINESS_SEGMENT_CODE],
    dc.[OTP_BUSINESS_SEGMENT_CODE],
    dc.[OTP_CLIENT_BUSINESS_SEGMENT],
    dc.[OTP_FINREP_SECTOR],
    dc.[OTP_LINE_OF_BUSINESS_CODE],
    dc.[OTP_LINE_OF_BUSINESS],
    dc.[OTP_LOCAL_LINE_OF_BUSINESS_CODE],
    dc.[OTP_LOCAL_LINE_OF_BUSINESS],
    dc.[OTP_MAIN_CLIENT_TYPE_CODE],
    dc.[OTP_MAIN_CLIENT_TYPE],
    dc.[OTP_REPORTING_CLIENT_TYPE_CODE],
    dc.[OTP_REPORTING_CLIENT_TYPE]
FROM ref.DimMappClient AS dc
JOIN rep.dim_customer AS c ON c.client_id_type = dc.id;

GO
--#END [rpt].[vw_dim_map_client]

--#BEGIN [rpt].[vw_fact_daily_deposits] | VIEW | modified 2026-10-28 17:00:33 | chars 2592 | sha256 CDE2AA0BE2C9F0C3A2603C05D251E51C4F2210DD93A4C3229E8D28B3D82BB653
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO





CREATE VIEW [rpt].[vw_fact_daily_deposits] AS
SELECT  
        a.[RowId]
       ,a.[RptDate]
       ,a.[typeprod]
       ,a.[MainType]
       ,a.[BranchIdOrg]
       ,a.[BranchId]
       ,c.[branch_name]
       ,a.[ProdId]
       ,a.[CcyDigCode]
       ,a.[CcyACode]
       ,a.[CustomrId]
       ,a.[CustomerName]
       ,a.[CrmCodeClient]
       ,a.[CrmCodeProd]
       ,a.[DepositBalance]
       ,a.[DepositBalanceAll]
       ,a.[DepositBalanceEur]
       ,a.[AccruedInterest]
       ,a.[AccruedInterestAll]
       ,a.[AccruedInterestEur]
       ,a.[GlClass]
       ,a.[AccountClass]
       ,a.[AccountClassDesc]
	   ,f.[Product_Code_Full]
       ,a.[OpenDate]
       ,d.renewaldate
       ,d.maturitydate
       ,CASE  WHEN a.autorollover = 'Y' THEN 'YES'  ELSE 'NO' END AS Autorollover
       ,d.tenor
       ,a.[InterestRateInv]
       ,a.[InterestRate]
       ,a.[ProdStatus]
       ,a.[IsNew]
       ,a.[Production]
       ,a.[ProductionAll]
       ,a.[DCIndicator]
       ,a.[InvAmt]
       ,a.[InvAmtAll]
       ,a.[ClientTypeId]
       ,b.OBA_MAINCLIENT_TYPE_CODE
       ,b.OBA_MAINCLIENT_TYPE
       ,b.OBA_SUBCLIENT_TYPE_CODE
       ,b.OBA_SUBCLIENT_TYPE
       ,b.OBA_DETALIEDCLIENT_TYPE_CODE
       ,b.OBA_DETALIEDCLIENT_TYPE
       ,NULL as FlagKey
       ,a.[Typ]
       ,dimcountry.alpha2_code as CountryOfRes
       ,a.[ProdIdDelta]
       ,a.[FI]
       ,a.[GlClassDescription]
       ,a.[WalkInd]
       ,a.[FCode]
       ,dimcountry.country
       ,a.[ProdTypeId]
       ,cl_mapdeb.id as client_id_type
       ,cust.customer_key as cl_key
       ,CONCAT(dimuser.first_name, ' ', dimuser.last_name) AS CrmFullName
       ,dimuser.flex_user_code
    
FROM dbo.FactDepositsDaily AS a

-- Dim Customer
LEFT JOIN rep.dim_customer AS cust
    ON cust.customer_id = a.CustomrId 
    AND a.rptdate between cust.effective_from and cust.effective_to

-- DimMappClient
LEFT JOIN ref.DimMappClient AS cl_mapdeb
    ON cust.client_id_type = cl_mapdeb.ID
LEFT JOIN ref.DimMappClient AS b
    ON a.[ClientTypeId] = b.ID

-- DimMappDeposits
LEFT JOIN [ref].[DimMappDeposits] f ON f.ID = a.prodtypeid

-- Branch
LEFT JOIN [ref].[branches] c ON c.branch_code = a.branchid

-- DimTdDaily
LEFT JOIN [dbo].[DimTDDaily] d ON d.prodid = a.prodid AND d.rptDate = a.rptdate

-- Country
LEFT JOIN [ref].[country] dimcountry ON cust.resident_country_code = dimcountry.country_code

-- User
LEFT JOIN ref.user_rel UR ON a.crmcodeclient=UR.OLD_ID
left join [rep].dim_user dimuser on dimuser.flex_user_code=UR.flex_user_code and a.RptDate between dimuser.effective_from and dimuser.effective_to


GO
--#END [rpt].[vw_fact_daily_deposits]

--#BEGIN [rpt].[vw_fact_daily_trx] | VIEW | modified 2026-12-15 10:35:45 | chars 24930 | sha256 978A0899944F4CE4E1CFB40600E12ADCEF6CEEF451940E0BBAD9A80F770D2711
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO



/* =====================================================================================
   rpt.vw_fact_daily_trx  -  one row per entry of rep.fact_daily_trx with every lookup resolved
   -------------------------------------------------------------------------------------
   Changed 06-Nov-2026 (all existing columns are unchanged, so rpt.vw_fact_daily_trx_Secured and the
   detailed reports work as before; the new columns are at the end and feed rep.trx_summary_daily):
     + commission_fee_eur            commission in EUR at the commission currency rate of the book date
     + input_user_sector_code / input_user_sector / input_user_department_code / input_user_department
                                      the input user's sector and department (rep.dim_user version of the entry)

   Client type and CRM / KAM history:
     As at the transaction  - this view: the customer version of the entry (debit / credit_customer_key)
                              and the CRM / KAM version (rep.dim_user) valid on the book date.
     As at the end of the period - rep.usp_client_as_at, called by rep.usp_rpt_trx_detailed and
                              rep.usp_rpt_trx_summary, so the detailed and summary reports resolve it
                              the same way.
   ===================================================================================== */
CREATE     VIEW [rpt].[vw_fact_daily_trx]
AS
SELECT
    -- DATES
     fct.reporting_dt
    ,fct.input_dt
    ,fct.book_dt
	,DATENAME(MONTH, fct.book_dt) AS book_month
    ,YEAR(fct.book_dt)            AS book_year
    ,fct.value_dt
    ,fct.initial_dts
    ,fct.auth_dts

    -- Transaction Rid
    ,fct.trx_type_id
    ,trt.trx_type
    ,trt.trx_type_code
    ,trt.trx_subtype
    ,trt.trx_subtype_code
    ,trt.trx_detailed_type
    ,trt.trx_detailed_type_code
    ,trt.channel                                                 AS trx_channel
    ,trt.trx_code_cbs
    ,trt.trx_desc_cbs
    ,trt.client_activity
    ,trt.client_initiated
    ,trt.comm_flag
    ,trt.prod_code_cbs
    ,trt.prod_desc_cbs
    ,trt.module                                                  AS trx_module
    ,trt.primary_client                                          AS rid_primary_client

    -- Transaction ID
    ,fct.trx_id
    ,fct.trx_id_entry
    ,fct.external_trx_id
    ,fct.orig_trx_id
    ,fct.trx_status

    -- Fact Add
    ,fta.trx_desc
    ,fta.sec_ref_no
	,fta.ssistep

    -- Trx Branch
    ,fct.trx_branch_id                                           AS cbs_trx_branch_id
    ,brn.branch_name                                             AS cbs_trx_branch_name
    ,CASE brn.record_status
         WHEN 'C' THEN brn.transferred_branch_code
         ELSE brn.branch_code
     END                                                           AS trx_branch_id
    ,CASE brn.record_status
         WHEN 'C' THEN brn.transferred_branch_name
         ELSE brn.branch_name
     END                                                           AS trx_branch_name
    ,brn.region_code                                             AS trx_branch_region_code
    ,brn.region_name                                             AS trx_branch_region_name

    -- Trx Amounts
    ,CAST(fct.trx_amount AS DECIMAL(19,2))                       AS trx_amount
    ,CAST(fct.trx_amount_all AS DECIMAL(19,2))                   AS trx_amount_all
    ,CAST(CASE trt.primary_client
              WHEN 'C' THEN fct.credit_amount
              WHEN 'D' THEN fct.debit_amount
              ELSE fct.trx_amount
          END AS DECIMAL(19,2))                                    AS pcl_trx_amount

    -- Converted Amounts
    ,CAST(fct.trx_amount * fxt.AllRate AS DECIMAL(19,2))       AS trx_amount_all_eod
    ,CAST(fct.trx_amount * fxt.EurRate AS DECIMAL(19,2))       AS trx_amount_eur
    ,CASE trt.primary_client
         WHEN 'C' THEN CAST(fct.credit_amount * fxc.AllRate AS DECIMAL(19,2))
         WHEN 'D' THEN CAST(fct.debit_amount * fxd.AllRate AS DECIMAL(19,2))
         ELSE CAST(fct.trx_amount * fxt.AllRate AS DECIMAL(19,2))
     END                                                           AS pcl_trx_amount_all
    ,CASE trt.primary_client
         WHEN 'C' THEN CAST(fct.credit_amount * fxc.EurRate AS DECIMAL(19,2))
         WHEN 'D' THEN CAST(fct.debit_amount * fxd.EurRate AS DECIMAL(19,2))
         ELSE CAST(fct.trx_amount * fxt.EurRate AS DECIMAL(19,2))
     END                                                           AS pcl_trx_amount_eur

    -- Currency
    ,fct.trx_currency
    ,trx_ccy.ccy_code                                            AS trx_currency_code

    -- Debit Customer
    ,fct.debit_customer_id
    ,ddc.customer_name                                           AS debit_customer_name
    ,ddmc.id                                                     AS id_cl_deb
    ,ddu.flex_user_code                                          AS crm_managing_id_deb
    ,NULLIF(LTRIM(RTRIM(CONCAT(ddu.first_name, ' ', ddu.last_name))), N'')  AS debit_crm_managing_name
    ,CASE dbran.record_status
         WHEN 'C' THEN dbran.transferred_branch_code
         ELSE dbran.branch_code
     END                                                           AS deb_branch_managing_code
    ,CASE dbran.record_status
         WHEN 'C' THEN dbran.transferred_branch_name
         ELSE dbran.branch_name
     END                                                           AS deb_branch_managing_name
	,ddu.sector_branch_code                                      AS deb_crm_sector_code
    ,ddu.sector_branch                                           AS deb_crm_sector
	,ddu.department_region_code                                      AS deb_crm_department_code
	,ddu.department_region                                      AS deb_crm_department
	,ddu.portfolio_type                                         AS deb_crm_portfolio_type
    ,fct.debit_account_id
    ,fct.debit_acc_branch_id                                     AS cbs_debit_acc_branch_id
    ,CASE adbran.record_status
         WHEN 'C' THEN adbran.transferred_branch_code
         ELSE adbran.branch_code
     END                                                           AS debit_acc_branch_id
    ,CASE adbran.record_status
         WHEN 'C' THEN adbran.transferred_branch_name
         ELSE adbran.branch_name
     END                                                           AS debit_acc_branch_name
    ,CAST(fct.debit_amount AS DECIMAL(19,2))                     AS debit_amount
    ,CAST(fct.debit_amount * fxd.AllRate AS DECIMAL(19,2))     AS debit_amount_ALL
    ,CAST(fct.debit_amount * fxd.eurrate AS DECIMAL(19,2))     AS debit_amount_EUR
    ,fct.debit_ccy
    ,deb_ccy.ccy_code                                            AS debit_ccy_code

    -- Credit Customer
    ,fct.credit_customer_id
    ,cdc.customer_name                                           AS credit_customer_name
    ,cdmc.id                                                     AS id_cl_cr
    ,cdu.flex_user_code                                          AS crm_managing_id_cred
    ,NULLIF(LTRIM(RTRIM(CONCAT(cdu.first_name, ' ', cdu.last_name))), N'')  AS credit_crm_managing_name
    ,CASE cbran.record_status
         WHEN 'C' THEN cbran.transferred_branch_code
         ELSE cbran.branch_code
     END                                                           AS cred_branch_managing_code
    ,CASE cbran.record_status
         WHEN 'C' THEN cbran.transferred_branch_name
         ELSE cbran.branch_name
     END                                                           AS cred_branch_managing_name
	,cdu.sector_branch_code                                         AS cred_crm_sector_code
    ,cdu.sector_branch                                           AS cred_crm_sector
	,cdu.department_region_code                                 AS cred_crm_department_code
	,cdu.department_region                                      AS cred_crm_department
	,cdu.portfolio_type                                         AS cred_crm_portfolio_type
    ,fct.credit_account_id
    ,fct.credit_acc_branch_id                                    AS cbs_credit_acc_branch_id
    ,CASE acbran.record_status
         WHEN 'C' THEN acbran.transferred_branch_code
         ELSE acbran.branch_code
     END                                                           AS credit_acc_branch_id
    ,CASE acbran.record_status
         WHEN 'C' THEN acbran.transferred_branch_name
         ELSE acbran.branch_name
     END                                                           AS credit_acc_branch_name
    ,CAST(fct.credit_amount AS DECIMAL(19,2))                    AS credit_amount
    ,CAST(fct.credit_amount * fxc.AllRate AS DECIMAL(19,2))    AS credit_amount_ALL
    ,CAST(fct.credit_amount * fxc.eurrate AS DECIMAL(19,2))    AS credit_amount_EUR
    ,fct.credit_ccy
    ,cre_ccy.ccy_code                                            AS credit_ccy_code

    -- Comission
    ,fct.is_commission
    ,CAST(fct.commission_fee AS DECIMAL(19,2))                   AS commission_fee
    ,CAST(fct.commission_fee_all AS DECIMAL(19,2))               AS cbs_commission_fee_all
    ,CAST(fct.commission_fee * fxcm.AllRate AS DECIMAL(19,2))  AS commission_fee_all
    ,fct.commission_ccy                                          AS commission_ccy_code
    ,com_ccy.ccy_code                                            AS commission_ccy
    ,CAST(fct.net_amount AS DECIMAL(19,2))                       AS net_amount
    ,fct.net_dir
    ,fct.is_forex
    ,fct.is_preferential_fx_rate
    ,fct.fx_rate

    -- Users
    ,fct.input_user_id
    ,CONCAT(iuk.first_name, ' ', iuk.last_name)                AS input_user_name
    ,fct.valid_user_id
    ,CONCAT(vuk.first_name, ' ', vuk.last_name)                AS valid_user_name

    ,fct.is_user_initiated
    ,fct.is_user_ho
    ,fct.is_cust_activity
    ,fct.is_same_cust
    ,fct.is_cust_initiated
    ,fct.is_card_trx
    ,fct.debit_customer_key
    ,fct.credit_customer_key
    ,fct.debit_account_key
    ,fct.credit_account_key
    ,fct.input_user_key
    ,fct.valid_user_key
    ,fct.branch_key

    ,fct.primary_client
    ,fct.primary_cl_key
    ,CASE
         WHEN fct.primary_cl_key = fct.debit_customer_key THEN ddu.flex_user_code
         WHEN fct.primary_cl_key = fct.credit_customer_key THEN cdu.flex_user_code
         ELSE NULL
     END                                                           AS prim_crm_managing_id
    ,CASE
         WHEN fct.primary_cl_key = fct.debit_customer_key THEN ddmc.id
         WHEN fct.primary_cl_key = fct.credit_customer_key THEN cdmc.id
         ELSE NULL
     END                                                           AS prim_cl_id_type

    -- DEBIT SIDE LOOKUPS
    ,ddmc.OTP_MAIN_CLIENT_TYPE_CODE                              AS debit_otp_mainclient_type_code
    ,ddmc.OTP_MAIN_CLIENT_TYPE                                   AS debit_otp_mainclient_type
    ,ddmc.OBA_MAINCLIENT_TYPE                                    AS debit_oba_mainclient_type
    ,ddmc.OBA_CLIENT_TYPE                                        AS debit_oba_client_type
    ,ddmc.OBA_CLIENT_TYPE_CODE                                   AS debit_oba_client_type_code
    ,ddmc.OBA_SUBCLIENT_TYPE                                     AS debit_oba_subclient_type
    ,ddmc.OBA_MAINCLIENT_TYPE_CODE                               AS debit_oba_mainclient_type_code
    ,ddmc.OBA_SUBCLIENT_TYPE_CODE                                AS debit_oba_subclient_type_code

    -- CREDIT SIDE LOOKUPS
    ,cdmc.OTP_MAIN_CLIENT_TYPE_CODE                              AS credit_otp_mainclient_type_code
    ,cdmc.OTP_MAIN_CLIENT_TYPE                                   AS credit_otp_mainclient_type
    ,cdmc.OBA_MAINCLIENT_TYPE                                    AS credit_oba_mainclient_type
    ,cdmc.OBA_CLIENT_TYPE                                        AS credit_oba_client_type
    ,cdmc.OBA_CLIENT_TYPE_CODE                                   AS credit_oba_client_type_code
    ,cdmc.OBA_SUBCLIENT_TYPE                                     AS credit_oba_subclient_type
    ,cdmc.OBA_MAINCLIENT_TYPE_CODE                               AS credit_oba_mainclient_type_code
    ,cdmc.OBA_SUBCLIENT_TYPE_CODE                                AS credit_oba_subclient_type_code

    -- PRIMARY CLIENT LOOKUPS
    ,CASE trt.primary_client
         WHEN 'C' THEN cdmc.OTP_MAIN_CLIENT_TYPE_CODE
         WHEN 'D' THEN ddmc.OTP_MAIN_CLIENT_TYPE_CODE
         ELSE NULL
     END                                                           AS pcl_otp_mainclient_type_code
    ,CASE trt.primary_client
         WHEN 'C' THEN cdmc.OTP_MAIN_CLIENT_TYPE
         WHEN 'D' THEN ddmc.OTP_MAIN_CLIENT_TYPE
         ELSE NULL
     END                                                           AS pcl_otp_mainclient_type
    ,CASE trt.primary_client
         WHEN 'C' THEN cdmc.OBA_MAINCLIENT_TYPE
         WHEN 'D' THEN ddmc.OBA_MAINCLIENT_TYPE
         ELSE NULL
     END                                                           AS pcl_oba_mainclient_type
    ,CASE trt.primary_client
         WHEN 'C' THEN cdmc.OBA_CLIENT_TYPE
         WHEN 'D' THEN ddmc.OBA_CLIENT_TYPE
         ELSE NULL
     END                                                           AS pcl_oba_client_type
    ,CASE trt.primary_client
         WHEN 'C' THEN cdmc.OBA_CLIENT_TYPE_CODE
         WHEN 'D' THEN ddmc.OBA_CLIENT_TYPE_CODE
         ELSE NULL
     END                                                           AS pcl_oba_client_type_code
    ,CASE trt.primary_client
         WHEN 'C' THEN cdmc.OBA_SUBCLIENT_TYPE
         WHEN 'D' THEN ddmc.OBA_SUBCLIENT_TYPE
         ELSE NULL
     END                                                           AS pcl_oba_subclient_type
    ,CASE trt.primary_client
         WHEN 'C' THEN cdmc.OBA_MAINCLIENT_TYPE_CODE
         WHEN 'D' THEN ddmc.OBA_MAINCLIENT_TYPE_CODE
         ELSE NULL
     END                                                           AS pcl_oba_mainclient_type_code
    ,CASE trt.primary_client
         WHEN 'C' THEN cdmc.OBA_SUBCLIENT_TYPE_CODE
         WHEN 'D' THEN ddmc.OBA_SUBCLIENT_TYPE_CODE
         ELSE NULL
     END                                                           AS pcl_oba_subclient_type_code

    -- CARD (rep.fact_trx_card)
    ,ftc.is_us_on_us
    ,ftc.is_others_on_us
    ,ftc.is_us_on_others
    ,ftc.terminal_id                                             AS card_terminal_id
    ,ftc.terminal_key                                            AS card_terminal_key
    ,ftc.trx_country_code                                        AS card_trx_country_code
	,ftc.card_country_code                                       as card_issuer_country_code
    ,cctc.country_all                                            AS card_trx_country
    ,cctc.country                                                AS card_country_name
    ,cctc.retail_risk                                            AS card_country_retail_risk
    ,cctc.corporate_risk                                         AS card_country_corporate_risk
    ,ftc.card_brand

    -- ATM / POS / MERCHANT
    ,dpos.terminal_id                                            AS pos_terminal_id
	,dpos.site_id
	,dpos.mcc_code
	,dpos.mcc_description
	,dpos.terminal_address
	,dpos.store_city
	,dpos.old_tid
	,dpos.integration_status_code
	,dpos.integration_status_code_name
    ,datm.cash_gl_account                                        AS atm_cash_gl_account
    ,datm.terminal_address                                       AS atm_terminal_address
	,datm.branch_code                                            as atm_branch_code
	,atmbran.branch_name                                         as atm_branch_name
	,datm.atm_owner                                              as atm_owner
	,datm.atm_offsite_flag                                       as atm_offsite_flag
    ,dmer.merchant_dba_name
    ,CASE merbran.record_status
         WHEN 'C' THEN merbran.transferred_branch_code
         ELSE merbran.branch_code
     END                                                           AS merchant_branch_code
    ,CASE merbran.record_status
         WHEN 'C' THEN merbran.transferred_branch_name
         ELSE merbran.branch_name
     END                                                           AS merchant_branch_name

    -- BRANCH TRX (rep.fact_trx_branch)
    ,ftb.cash_ordering_customer_id
	,codc.customer_name AS cash_ordering_customer_name
    ,ftb.terminal_id                                             AS branch_terminal_id
    ,ftb.rfid_card_number
    ,ftb.rfid_card_user

    -- INCOMING / OUTGOING (rep.fact_trx_io)
    ,fio.counterparty_value_date
    ,fio.beneficiary_iban
    ,fio.beneficiary_bank_id
    ,fio.beneficiary_customer
    ,fio.ordering_bank_id
    ,fio.ordering_customer
    ,fio.ordering_iban
    ,fio.correspondent_bank_id
    ,fio.creditor_address_1
    ,fio.creditor_address_2
    ,fio.creditor_address_3
    ,fio.creditor_country
    ,ctc.country                                                 AS creditor_country_name
    ,ctc.country_all                                             AS creditor_country_all
    ,ctc.retail_risk                                             AS creditor_country_retail_risk
    ,ctc.corporate_risk                                          AS creditor_country_corporate_risk
    ,fio.debtor_address_1
    ,fio.debtor_address_2
    ,fio.debtor_address_3
    ,fio.debtor_country
    ,ctd.country                                                 AS debtor_country_name
    ,ctd.country_all                                             AS debtor_country_all
    ,ctd.retail_risk                                             AS debtor_country_retail_risk
    ,ctd.corporate_risk                                          AS debtor_country_corporate_risk
    ,fio.charge_bearer
    ,CAST(fio.charge_fee AS DECIMAL(19,2))                       AS charge_fee
    ,CAST(fio.charge_fee_all AS DECIMAL(19,2))                   AS cbs_charge_fee_all
	,CAST(fio.charge_fee * fxch.AllRate AS DECIMAL(19,2))        as charge_fee_all
    ,fio.charge_ccy
    ,chg_ccy.ccy_code                                            AS charge_ccy_code
    ,fio.is_cross_bordered

    -- + BIC (ref.bic_codes)
    ,bic_ord.BANK_NAME                                           AS ordering_bank_name
    ,bic_cor.BANK_NAME                                           AS correspondent_bank_name
    ,bic_ben.BANK_NAME                                           AS beneficiary_bank_name

    -- ADDED 06-Nov-2026 for rep.trx_summary_daily (not exposed by rpt.vw_fact_daily_trx_Secured)
    ,CAST(fct.commission_fee * fxcm.EurRate AS DECIMAL(19,2))  AS commission_fee_eur
    ,iuk.sector_branch_code                                      AS input_user_sector_code
    ,iuk.sector_branch                                           AS input_user_sector
    ,iuk.department_region_code                                  AS input_user_department_code
    ,iuk.department_region                                       AS input_user_department

FROM rep.fact_daily_trx AS fct

-- Trx Type Rid
LEFT JOIN ref.trx_type_rid    AS trt      ON  trt.id = fct.trx_type_id

-- Fact tables
LEFT JOIN rep.fact_trx_add    AS fta      ON  fta.trx_id_entry = fct.trx_id_entry
-- CARD / ATM / POS / MERCHANT
LEFT JOIN rep.fact_trx_card   AS ftc      ON  ftc.trx_id_entry = fct.trx_id_entry
LEFT JOIN rep.dim_atm         AS datm     ON  datm.atm_key = ftc.terminal_key
LEFT JOIN rep.dim_pos         AS dpos     ON  dpos.pos_key = ftc.terminal_key
LEFT JOIN rep.dim_merchant    AS dmer     ON  dmer.app_reference = dpos.app_reference
-- BRANCH TRX
LEFT JOIN rep.fact_trx_branch AS ftb      ON  ftb.trx_id_entry = fct.trx_id_entry
LEFT JOIN rep.dim_customer codc ON codc.customer_id = ftb.cash_ordering_customer_id and codc.is_current = 1
-- INCOMING / OUTGOING
LEFT JOIN  rep.fact_trx_io     AS fio      ON  fio.trx_id_entry = fct.trx_id_entry

-- DEBIT
LEFT JOIN rep.dim_customer    AS ddc      ON  ddc.customer_key = fct.debit_customer_key
LEFT JOIN ref.DimMappClient   AS ddmc     ON  ddmc.id = ddc.client_id_type
LEFT JOIN ref.user_rel        AS dur      ON  dur.old_id = ddc.crm_managing_id
LEFT JOIN rep.dim_user        AS ddu      ON  ddu.flex_user_code = dur.flex_user_code
                                                AND fct.book_dt BETWEEN ddu.effective_from AND ddu.effective_to
LEFT JOIN ref.branches        AS dbran    ON  dbran.branch_code = ddu.branch_code
                                                AND fct.book_dt BETWEEN dbran.effective_from AND dbran.effective_to
LEFT JOIN ref.branches        AS adbran   ON  adbran.branch_code = fct.debit_acc_branch_id
                                                AND fct.book_dt BETWEEN adbran.effective_from AND adbran.effective_to

-- CREDIT
LEFT JOIN rep.dim_customer    AS cdc      ON  cdc.customer_key = fct.credit_customer_key
LEFT JOIN ref.DimMappClient   AS cdmc     ON  cdmc.id = cdc.client_id_type
LEFT JOIN ref.user_rel        AS cur      ON  cur.old_id = cdc.crm_managing_id
LEFT JOIN rep.dim_user        AS cdu      ON  cdu.flex_user_code = cur.flex_user_code
                                                AND fct.book_dt BETWEEN cdu.effective_from AND cdu.effective_to
LEFT JOIN ref.branches        AS cbran    ON  cbran.branch_code = cdu.branch_code
                                                AND fct.book_dt BETWEEN cbran.effective_from AND cbran.effective_to
LEFT JOIN ref.branches        AS acbran   ON  acbran.branch_code = fct.credit_acc_branch_id
                                                AND fct.book_dt BETWEEN acbran.effective_from AND acbran.effective_to
LEFT JOIN ref.branches        AS merbran   ON  merbran.branch_code = dmer.branch_code
                                                AND fct.book_dt BETWEEN merbran.effective_from AND merbran.effective_to
LEFT JOIN ref.branches        AS atmbran   ON  atmbran.branch_code = datm.branch_code
                                                AND fct.book_dt BETWEEN atmbran.effective_from AND atmbran.effective_to
-- Branches
LEFT JOIN ref.branches        AS brn      ON  brn.branch_key = fct.branch_key

-- Users
LEFT JOIN rep.dim_user        AS iuk      ON  iuk.employee_key = fct.input_user_key
LEFT JOIN rep.dim_user        AS vuk      ON  vuk.employee_key = fct.valid_user_key

-- Exchange Rates
LEFT JOIN ref.FactExRates     AS fxt      ON  fxt.RptDate = fct.book_dt
                                                AND fxt.CcyDigCode = fct.trx_currency
LEFT JOIN ref.FactExRates     AS fxcm     ON  fxcm.RptDate = fct.book_dt
                                                AND fxcm.CcyDigCode = fct.commission_ccy
LEFT JOIN ref.FactExRates     AS fxd      ON  fxd.RptDate = fct.book_dt
                                                AND fxd.CcyDigCode = fct.debit_ccy
LEFT JOIN ref.FactExRates     AS fxc      ON  fxc.RptDate = fct.book_dt
                                                AND fxc.CcyDigCode = fct.credit_ccy
LEFT JOIN ref.FactExRates     AS fxch      ON  fxch.RptDate = fct.book_dt
                                                AND fxch.CcyDigCode = fio.charge_ccy

-- Currencies
LEFT JOIN
(
    SELECT
         Ccy_Digit_Code
        ,MIN(ccy_code) AS ccy_code
    FROM ref.currency
    GROUP BY Ccy_Digit_Code
)                                 AS trx_ccy  ON  trx_ccy.Ccy_Digit_Code = fct.trx_currency
LEFT JOIN
(
    SELECT
         Ccy_Digit_Code
        ,MIN(ccy_code) AS ccy_code
    FROM ref.currency
    GROUP BY Ccy_Digit_Code
)                                 AS deb_ccy  ON  deb_ccy.Ccy_Digit_Code = fct.debit_ccy
LEFT JOIN
(
    SELECT
         Ccy_Digit_Code
        ,MIN(ccy_code) AS ccy_code
    FROM ref.currency
    GROUP BY Ccy_Digit_Code
)                                 AS cre_ccy  ON  cre_ccy.Ccy_Digit_Code = fct.credit_ccy
LEFT JOIN
(
    SELECT
         Ccy_Digit_Code
        ,MIN(ccy_code) AS ccy_code
    FROM ref.currency
    GROUP BY Ccy_Digit_Code
)                                 AS com_ccy  ON  com_ccy.Ccy_Digit_Code = fct.commission_ccy
LEFT JOIN
(
    SELECT
         Ccy_Digit_Code
        ,MIN(ccy_code) AS ccy_code
    FROM ref.currency
    GROUP BY Ccy_Digit_Code
)                                 AS chg_ccy  ON  chg_ccy.Ccy_Digit_Code = fio.charge_ccy

-- Countries
LEFT JOIN ref.country         AS cctc     ON  cctc.country_code = ftc.trx_country_code
LEFT JOIN ref.country         AS ctc      ON  ctc.country_code = fio.creditor_country
LEFT JOIN ref.country         AS ctd      ON  ctd.country_code = fio.debtor_country

-- BIC CODES
LEFT JOIN ref.bic_codes       AS bic_ord  ON  bic_ord.BIC_CODE = LEFT(fio.ordering_bank_id + REPLICATE('X', 11), 11)
LEFT JOIN ref.bic_codes       AS bic_cor  ON  bic_cor.BIC_CODE = LEFT(fio.correspondent_bank_id + REPLICATE('X', 11), 11)
LEFT JOIN ref.bic_codes       AS bic_ben  ON  bic_ben.BIC_CODE = LEFT(fio.beneficiary_bank_id + REPLICATE('X', 11), 11)


GO
--#END [rpt].[vw_fact_daily_trx]

--#BEGIN [rpt].[vw_retail_risk_vintage_indicators] | VIEW | modified 2026-09-21 10:04:39 | chars 1295 | sha256 8346D4FDB7810234D584C7E1B4444FAA962A282496F87C094CF018AF3AA7A563
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO



CREATE VIEW [rpt].[vw_retail_risk_vintage_indicators] AS
SELECT  a.Client
	   ,a.DataDisb
	   ,a.DataInventar
	   ,a.DegaKredi
	   ,a.DegaKrediseKod
	   ,a.DegaKrediseName
	   ,a.Dpd
	   ,a.EomCD
	   ,a.IdKredia
	   ,a.Initial_Disb_Date
	   ,a.KlientId
	   ,a.Monedha
	   ,a.Monthid
	   ,a.OBA_MainProduct_Type
	   ,a.OBA_MainProduct_Type_Code
	   ,a.ObaClientType
	   ,a.ObaMainType
	   ,a.Product_Code
	   ,a.Product_Code_Description
	   ,a.QuarterID
	   ,a.RegionKod
	   ,a.RegionName
	   ,a.RiskIndicator
	   ,a.RptDate
	   ,a.ShumaTranshit
	   ,a.ShumaTranshitKVTotal
	   ,a.YearId
       ,cl_mapdeb.id as client_id_type
	   ,du.flex_user_code
       ,cust.customer_key as cl_key

FROM dbo.RiskVintageIndicator AS a
LEFT JOIN rep.dim_customer AS cust
    ON cust.customer_id = a.KlientId 
    AND (cust.effective_from IS NULL OR cust.effective_from <= a.RptDate) 
    AND (cust.effective_to IS NULL OR cust.effective_to >= a.RptDate)
LEFT JOIN ref.DimMappClient AS cl_mapdeb
    ON cust.client_id_type = cl_mapdeb.ID
left join ref.user_rel ur on ur.old_id = cust.crm_managing_id
left join rep.dim_user du on du.flex_user_code=ur.flex_user_code
 AND (du.effective_from IS NULL OR du.effective_from <= a.RptDate) 
    AND (du.effective_to IS NULL OR du.effective_to >= a.RptDate)
	; 
    

GO
--#END [rpt].[vw_retail_risk_vintage_indicators]

--#BEGIN [rpt].[vw_retail_risk_vintage_indicators_dashboard] | VIEW | modified 2026-09-22 17:48:08 | chars 1211 | sha256 135C15072CB9FB5CD30D92FA3AC138489CBF8FED07374721AE7137ED0CF4C743
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO




CREATE VIEW [rpt].[vw_retail_risk_vintage_indicators_dashboard] AS
 
 SELECT  
	    a.rptdate
	   ,a.Region
	   ,a.BranchCode
	   ,a.BranchName
	   ,a.M1290HousingRatio as Ratio
	   ,'M1290HousingRatio' as Ratio_Type

FROM dbo.M1290HousingRatio AS a

union all

SELECT  
	    a.rptdate
	   ,a.Region
	   ,a.BranchCode
	   ,a.BranchName
	   ,a.M630CashLoansRatio
	   ,'M630CashLoansRatio' as Ratio_Type

FROM dbo.M630CashLoansRatio AS a

union all

SELECT  
	    a.rptdate
	   ,a.Region
	   ,a.BranchCode
	   ,a.BranchName
	   ,a.M630MSELoansRatio
	   ,'M630MSELoansRatio' as Ratio_Type

FROM dbo.M630MSELoansRatio AS a

union all

SELECT  
	    a.rptdate
	   ,a.Region
	   ,a.BranchCode
	   ,a.BranchName
	   ,a.PISecuredOverriderate
	   ,'PISecuredOverrideRate' as Ratio_Type

FROM dbo.[PISecuredOverrideRate ] AS a

union all

SELECT  
	    a.rptdate
	   ,a.Region
	   ,a.BranchCode
	   ,a.BranchName
	   ,a.OverrideCashLoansRate	   
	   ,'OverrideCashLoansRate' as Ratio_Type

FROM dbo.OverrideCashLoansRate AS a
  
union all

SELECT  
	    a.rptdate
	   ,a.Region
	   ,a.BranchCode
	   ,a.BranchName
	   ,a.SensitiveStockRatio
	   ,'SensitiveStockRatio' as Ratio_Type

FROM dbo.SensitiveStockRatio AS a

GO
--#END [rpt].[vw_retail_risk_vintage_indicators_dashboard]

--#BEGIN [rpt].[vw_TotalLoans3monthsDisb] | VIEW | modified 2026-09-21 10:29:12 | chars 992 | sha256 96C2D3FEEDDAB60EC0C05F37A85179DC02482711D78FAC870A774ED0A2BA8A8C
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO




CREATE VIEW [rpt].[vw_TotalLoans3monthsDisb] AS
SELECT  a.CBS_PRODUCT_CODE
	   ,a.DATA_DISBURSIMIT
	   ,a.Dega
	   ,a.EMRI_I_KLIENTIT
	   ,a.ID_KLIENTI
	   ,a.IdKredia
	   ,a.Monedha
	   ,a.Product_Code_Description
	   ,a.RptDate
	   ,a.ShumaTranshTotal
	   ,a.ShumaTranshTotalKV
       ,cl_mapdeb.id as client_id_type
	   ,du.flex_user_code
       ,cust.customer_key as cl_key

FROM dbo.TotalLoans3monthsDisb AS a
LEFT JOIN rep.dim_customer AS cust
    ON cust.customer_id = a.ID_KLIENTI 
    AND (cust.effective_from IS NULL OR cust.effective_from <= a.RptDate) 
    AND (cust.effective_to IS NULL OR cust.effective_to >= a.RptDate)
LEFT JOIN ref.DimMappClient AS cl_mapdeb
    ON cust.client_id_type = cl_mapdeb.ID
left join ref.user_rel ur on ur.old_id = cust.crm_managing_id
left join rep.dim_user du on du.flex_user_code=ur.flex_user_code
 AND (du.effective_from IS NULL OR du.effective_from <= a.RptDate) 
    AND (du.effective_to IS NULL OR du.effective_to >= a.RptDate)
	; 
    

GO
--#END [rpt].[vw_TotalLoans3monthsDisb]

--#BEGIN [rpt].[vw_Routing] | VIEW | modified 2026-10-30 09:50:50 | chars 8583 | sha256 1340802D1501C743A708872B78A745EC99CDC141271C7F2F929612055C59BE4A
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE VIEW [rpt].[vw_Routing]
AS

With
Routing AS
(
    SELECT
        CONCAT(YEAR(a.book_dt), MONTH(a.book_dt)) AS monthId,
        YEAR(a.book_dt) AS trxYear,
        a.book_dt AS EOMDate,
        a.trx_subtype,                        
        a.trx_channel,                         
		a.credit_customer_key as cust_key,
        a.credit_customer_id AS credit_customer_id,
        a.credit_customer_name AS credit_customer_name,
        SUM(a.trx_amount_all) AS trx_amount_all,
        SUM(a.trx_amount_eur) AS trx_amount_eur,
        A.crm_managing_id_cred AS crm_kam_code,
        a.credit_crm_managing_name AS crm_kam_name,
		a.credit_oba_client_type_code as OBA_Customer_Type_Code,
        a.credit_oba_client_type AS OBA_Customer_Type,
        a.credit_oba_subclient_type AS OBA_customer_Subtype,
		a.id_cl_cr as id_type,
		a.credit_oba_subclient_type_code as subtype_code,
        CASE a.cred_crm_portfolio_type
			WHEN 'BCRM' THEN a.cred_branch_managing_code
			WHEN 'BKAM' THEN a.cred_crm_sector_code
		END AS branch_sector_code,
        CASE a.cred_crm_portfolio_type
			WHEN 'BCRM' THEN a.cred_branch_managing_name
			WHEN 'BKAM' THEN a.cred_crm_sector
		END AS branch_sector_name,
 

        a.credit_oba_mainclient_type AS OBA_MainClient_Type,   
        a.cred_crm_portfolio_type AS CRM_Portfolio_Type         
    FROM [rpt].[vw_fact_daily_trx] a
	
    WHERE 
        a.client_activity = '1'
		AND a.credit_oba_mainclient_type_code <>103
		AND a.credit_oba_client_type_code in (1002, 1003)
        AND a.client_initiated = '1'
        AND a.comm_flag = '0'
        AND a.trx_status = 'V'
        AND a.is_same_cust = '0'
  
    GROUP BY
        a.credit_customer_id,
        a.credit_customer_name,
        a.book_dt,
        a.trx_subtype,                        
        a.trx_channel,                        
        CONCAT(YEAR(a.book_dt), MONTH(a.book_dt)),
        YEAR(a.book_dt),
        a.credit_oba_client_type,
        a.credit_oba_subclient_type,
        a.crm_managing_id_cred,
		a.credit_oba_subclient_type_code,
		a.id_cl_cr,
        a.credit_crm_managing_name,
		a.cred_branch_managing_code,
		a.cred_crm_portfolio_type,
		a.cred_branch_managing_name,
		a.cred_crm_sector_code,
		a.cred_crm_sector,
		a.credit_customer_key,
		a.credit_oba_client_type_code,
        a.credit_oba_mainclient_type                    
),

Ranked AS
(
    /* rn = 1 marks the customer's last transaction day of each month (all subtypes) */
    SELECT
        t.*,
        MONTH(t.EOMDate) AS trxMonth,
        ROW_NUMBER() OVER
        (
            PARTITION BY
                t.credit_customer_id,
                t.trxYear,
                MONTH(t.EOMDate)
            ORDER BY t.EOMDate DESC, t.cust_key DESC
        ) AS rn
    FROM Routing t
),

MonthDetails AS
(
    /* Every row gets the details of its customer-month (copied from the rn = 1 row) */
    SELECT
        r.credit_customer_id,
        r.trxYear,
        r.trxMonth,
        r.trx_subtype,
        r.trx_channel,
        r.trx_amount_all,
        r.trx_amount_eur,
        MAX(CASE WHEN r.rn = 1 THEN r.cust_key END)               OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_cust_key,
        MAX(CASE WHEN r.rn = 1 THEN r.credit_customer_name END)   OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_credit_customer_name,
        MAX(CASE WHEN r.rn = 1 THEN r.id_type END)                OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_id_type,
        MAX(CASE WHEN r.rn = 1 THEN r.subtype_code END)           OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_subtype_code,
        MAX(CASE WHEN r.rn = 1 THEN r.crm_kam_name END)           OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_crm_kam_name,
        MAX(CASE WHEN r.rn = 1 THEN r.crm_kam_code END)           OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_crm_kam_code,
        MAX(CASE WHEN r.rn = 1 THEN r.OBA_Customer_Type_Code END) OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_OBA_Customer_Type_Code,
        MAX(CASE WHEN r.rn = 1 THEN r.OBA_Customer_Type END)      OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_OBA_Customer_Type,
        MAX(CASE WHEN r.rn = 1 THEN r.OBA_customer_Subtype END)   OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_OBA_customer_Subtype,
        MAX(CASE WHEN r.rn = 1 THEN r.branch_sector_code END)     OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_branch_sector_code,
        MAX(CASE WHEN r.rn = 1 THEN r.branch_sector_name END)     OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_branch_sector_name,
        MAX(CASE WHEN r.rn = 1 THEN r.OBA_MainClient_Type END)    OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_OBA_MainClient_Type, 
        MAX(CASE WHEN r.rn = 1 THEN r.CRM_Portfolio_Type END)     OVER (PARTITION BY r.credit_customer_id, r.trxYear, r.trxMonth) AS m_CRM_Portfolio_Type   
    FROM Ranked r
)

SELECT
    d.credit_customer_id AS Customer_ID,
    d.m_cust_key AS cust_key,
    d.m_credit_customer_name AS Customer_Name,
    d.m_id_type AS id_type,
    d.m_subtype_code AS subtype_code,
    d.m_crm_kam_name AS CRM_KAM_Name,
    d.m_crm_kam_code AS crm_kam_code,
    d.m_OBA_Customer_Type_Code AS OBA_Customer_Type_Code,
    d.m_OBA_Customer_Type AS OBA_Customer_Type,
    d.m_OBA_customer_Subtype AS OBA_Customer_SubType,
    d.m_branch_sector_code AS CRM_KAM_Branch_Code,
    d.m_branch_sector_name AS CRM_KAM_Branch_Name,
    d.trxYear AS [YEAR],
    d.trx_subtype,
    d.trx_channel,
    d.m_OBA_MainClient_Type AS OBA_MainClient_Type,   
    d.m_CRM_Portfolio_Type AS CRM_Portfolio_Type,     

    ISNULL(SUM(CASE WHEN d.trxMonth =  1 THEN d.trx_amount_all END), 0) AS Volume_January_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth =  2 THEN d.trx_amount_all END), 0) AS Volume_February_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth =  3 THEN d.trx_amount_all END), 0) AS Volume_March_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth =  4 THEN d.trx_amount_all END), 0) AS Volume_April_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth =  5 THEN d.trx_amount_all END), 0) AS Volume_May_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth =  6 THEN d.trx_amount_all END), 0) AS Volume_June_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth =  7 THEN d.trx_amount_all END), 0) AS Volume_July_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth =  8 THEN d.trx_amount_all END), 0) AS Volume_August_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth =  9 THEN d.trx_amount_all END), 0) AS Volume_September_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth = 10 THEN d.trx_amount_all END), 0) AS Volume_October_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth = 11 THEN d.trx_amount_all END), 0) AS Volume_November_ALL,
    ISNULL(SUM(CASE WHEN d.trxMonth = 12 THEN d.trx_amount_all END), 0) AS Volume_December_ALL,
    ISNULL(SUM(d.trx_amount_all), 0) AS Volume_Total_ALL,

    ISNULL(SUM(CASE WHEN d.trxMonth =  1 THEN d.trx_amount_eur END), 0) AS Volume_January_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth =  2 THEN d.trx_amount_eur END), 0) AS Volume_February_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth =  3 THEN d.trx_amount_eur END), 0) AS Volume_March_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth =  4 THEN d.trx_amount_eur END), 0) AS Volume_April_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth =  5 THEN d.trx_amount_eur END), 0) AS Volume_May_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth =  6 THEN d.trx_amount_eur END), 0) AS Volume_June_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth =  7 THEN d.trx_amount_eur END), 0) AS Volume_July_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth =  8 THEN d.trx_amount_eur END), 0) AS Volume_August_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth =  9 THEN d.trx_amount_eur END), 0) AS Volume_September_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth = 10 THEN d.trx_amount_eur END), 0) AS Volume_October_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth = 11 THEN d.trx_amount_eur END), 0) AS Volume_November_EUR,
    ISNULL(SUM(CASE WHEN d.trxMonth = 12 THEN d.trx_amount_eur END), 0) AS Volume_December_EUR,
    ISNULL(SUM(d.trx_amount_eur), 0) AS Volume_Total_EUR

FROM MonthDetails d
GROUP BY
    d.credit_customer_id,
    d.m_cust_key,
    d.m_credit_customer_name,
    d.m_id_type,
    d.m_subtype_code,
    d.m_crm_kam_name,
    d.m_crm_kam_code,
    d.m_OBA_Customer_Type_Code,
    d.m_OBA_Customer_Type,
    d.m_OBA_customer_Subtype,
    d.m_branch_sector_code,
    d.m_branch_sector_name,
    d.trxYear,
    d.trx_subtype,
    d.trx_channel,
    d.m_OBA_MainClient_Type,  
    d.m_CRM_Portfolio_Type    

GO
--#END [rpt].[vw_Routing]

--#BEGIN [rpt].[vw_daily_active_clients_Secured] | VIEW | modified 2026-12-10 11:58:24 | chars 3591 | sha256 21A28DA9481520938BB3E228A399C8AAE973D114134B50BC471D5B23BA512043
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO





CREATE     VIEW [rpt].[vw_daily_active_clients_Secured]
AS
SELECT 
	   t.[NRP] AS NRP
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

          AND m.customer_portfolio_scope IS NULL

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
                   AND  sv.report_code    = 'RPT_CACT'
                   AND  sv.predicate_type = 'BRANCH_SCOPE'
                   AND  sv.predicate_code = m.branch_scope_code
                   AND  sv.member_value   = CAST(t.[DEGA_CODE] AS VARCHAR(50))))
   ));


GO
--#END [rpt].[vw_daily_active_clients_Secured]

--#BEGIN [rpt].[vw_fact_daily_deposits_Secured] | VIEW | modified 2026-12-07 14:50:19 | chars 3968 | sha256 93099A289452FF164C2D46442E4D5AE6C85B8FA4966EFBA2DE1F61B12C05EF84
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


CREATE     VIEW [rpt].[vw_fact_daily_deposits_Secured]
AS
SELECT 
       t.[RowId]
      ,t.[RptDate]
      ,t.[typeprod]
      ,t.[MainType]
      ,t.[BranchIdOrg]
      ,t.[BranchId]
      ,t.[branch_name]
      ,t.[ProdId]
      ,t.[CcyDigCode]
      ,t.[CcyACode]
	  ,t.[CustomrId] AS CustomrId
      ,CASE t.[OBA_SUBCLIENT_TYPE_CODE]
            WHEN '1010' THEN 'STAFF'
            WHEN '1009' THEN 'PRIVATE BANKING'
            ELSE t.[CustomerName]
       END AS CustomerName
      ,t.[CrmCodeClient]
      ,t.[CrmCodeProd]
      ,t.[DepositBalance]
      ,t.[DepositBalanceAll]
      ,t.[DepositBalanceEur]
      ,t.[AccruedInterest]
      ,t.[AccruedInterestAll]
      ,t.[AccruedInterestEur]
      ,t.[GlClass]
      ,t.[AccountClass]
      ,t.[AccountClassDesc]
      ,t.[Product_Code_Full]
      ,t.[OpenDate]
      ,t.[renewaldate]
      ,t.[maturitydate]
      ,t.[Autorollover]
      ,t.[tenor]
      ,t.[InterestRateInv]
      ,t.[InterestRate]
      ,t.[ProdStatus]
      ,t.[IsNew]
      ,t.[Production]
      ,t.[ProductionAll]
      ,t.[DCIndicator]
      ,t.[InvAmt]
      ,t.[InvAmtAll]
      ,t.[ClientTypeId]
      ,t.[OBA_MAINCLIENT_TYPE_CODE]
      ,t.[OBA_MAINCLIENT_TYPE]
      ,t.[OBA_SUBCLIENT_TYPE_CODE]
      ,t.[OBA_SUBCLIENT_TYPE]
      ,t.[OBA_DETALIEDCLIENT_TYPE_CODE]
      ,t.[OBA_DETALIEDCLIENT_TYPE]
      ,t.[FlagKey]
      ,t.[Typ]
      ,t.[CountryOfRes]
      ,t.[ProdIdDelta]
      ,t.[FI]
      ,t.[GlClassDescription]
      ,t.[WalkInd]
      ,t.[FCode]
      ,t.[country]
      ,t.[ProdTypeId]
      ,t.[client_id_type]
      ,t.[cl_key]
      ,t.[CrmFullName]
      ,t.[flex_user_code]
FROM   rpt.vw_fact_daily_deposits AS t
CROSS  JOIN sec.fn_current_employee() AS me
JOIN   sec.user_access AS ua
       ON  ua.flex_user_code = me.flex_user_code
       AND ua.report_code    = 'RPT_DEPOSITS'
WHERE  ua.access_level = 'FULL'
   OR (ua.access_level = 'SCOPED' AND EXISTS (
        SELECT 1
        FROM   sec.user_rule_matrix AS m
        WHERE  m.flex_user_code = me.flex_user_code
          AND  m.report_code    = 'RPT_DEPOSITS'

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
                        AND sv.report_code    = 'RPT_DEPOSITS'
                        AND sv.predicate_type = 'CUSTOMER_PORTFOLIO'
                        AND sv.predicate_code = m.customer_portfolio_scope
                        AND sv.member_value   = cp.owner_flex_user_code
                 WHERE  cp.customer_no = CAST(t.[cl_key] AS VARCHAR(50))))

          AND (m.portfolio_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_DEPOSITS'
                   AND  sv.predicate_type = 'PORTFOLIO_SCOPE'
                   AND  sv.predicate_code = m.portfolio_scope_code
                   AND  sv.member_value   = CAST(t.[CrmCodeClient] AS VARCHAR(50))))

          AND m.input_user_scope_code IS NULL

          AND (m.branch_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_DEPOSITS'
                   AND  sv.predicate_type = 'BRANCH_SCOPE'
                   AND  sv.predicate_code = m.branch_scope_code
                   AND  sv.member_value   = CAST(t.[BranchId] AS VARCHAR(50))))
   ));


GO
--#END [rpt].[vw_fact_daily_deposits_Secured]

--#BEGIN [rpt].[vw_fact_daily_loans_Secured] | VIEW | modified 2026-12-07 16:10:28 | chars 4480 | sha256 883CF7A0EEA26F137D217788B44025258216C67F0E869B10E19B032D201BB131
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO




/*-- rpt.vw_fact_daily_loans_Secured  [HAND-MAINTAINED] -----------------------
  Reads dbo.LoanInventoryView directly. Will report SECURED_VIEW_DRIFT.
----------------------------------------------------------------------------*/
CREATE     VIEW [rpt].[vw_fact_daily_loans_Secured]
AS
SELECT 

       t.[Region_Code]
      ,t.[Region]
      ,t.[Open_Branch_Code]
      ,t.[Open_Branch]
      ,t.[Crm_Branch_Code]
      ,t.[Crm_Branch]
      ,t.[Crm_Client_Code]
      ,t.[Crm_Client]
      ,t.[Client_ID] AS Client_ID
      ,CASE T.OBA_SUBCLIENT_TYPE_code
			WHEN '1010' THEN 'STAFF'
            WHEN '1009' THEN 'PRIVATE BANKING'
            ELSE t.[Client]
		END AS Client
      ,t.[Product_ID]
      ,t.[Product_Main_Type]
      ,t.[Product_Category]
      ,t.[Product_Code]
      ,t.[Product_Description]
      ,t.[OBA_DetailedProduct_Type]
      ,t.[OTP_Product_Code_Name]
      ,t.[Reporting_Oba_Client_Type]
      ,t.[Oba_Main_Type_Code]
      ,t.[Oba_Main_Type]
      ,t.[Oba_Detailed_Client_Type_Code]
      ,t.[Oba_Detailed_Client_Type]
      ,t.[Activity_Code]
      ,t.[Activity_Sector]
      ,t.[Initial_Disb_Date]
      ,t.[Disb_Date]
      ,t.[Maturity_Date]
      ,t.[Currency_Code]
      ,t.[Currency]
      ,t.[Limit_Approved]
      ,t.[Disbursment_Amount]
      ,t.[Disbursment_Amount_ALL]
      ,t.[Principal]
      ,t.[Principal_ALL]
      ,t.[Total_Outstanding]
      ,t.[Total_Outstanding_ALL]
      ,t.[Group_Id]
      ,t.[Group_Name]
      ,t.[Total_Overdue]
      ,t.[Interest_Overdue]
      ,t.[Principal_Overdue]
      ,t.[Penalties]
      ,t.[Status_BOA_Flex_Detailed_Code]
      ,t.[Status_BOA_Code]
      ,t.[Status_BOA]
      ,t.[Provisions]
      ,t.[Provison_Amount]
      ,t.[Loan_Purpose]
      ,t.[Next_installement_date]
      ,t.[Days_Overdue]
      ,t.[Index_Code]
      ,t.[Rate_Base]
      ,t.[Spread]
      ,t.[Interest]
      ,t.[Hedged_Unhedged]
      ,t.[Restructured]
      ,t.[Linked_Collaterals_Value]
      ,t.[No_of_Linked_Collaterals]
      ,t.[Accrued_Interest]
      ,t.[Accrued_Interest_ALL]
      ,t.[Next_repricing_date]
      ,t.[Turnover]
      ,t.[Legal_Action]
      ,t.[Original_Account]
      ,t.[Old_Id]
      ,t.[Old_Account_Id_Ovd]
      ,t.[Principal_GL]
      ,t.[Accrued_Interest_GL]
      ,t.[rpt_date]
      ,t.[MINIMUM_INTERES_RATE]
      ,t.[Status_BOA_MONTHLY]
      ,t.[ID]
      ,t.[Upload_Date]
      ,t.[Unused_Amount]
      ,t.[Unused_Amount_ALL]
      ,t.[Future_Interest]
      ,t.[Future_Interest_ALL]
      ,t.[VAT]
      ,t.[VAT_ALL]
      ,t.[AvgLoanBalance]
      ,t.[AvgLoanBalanceAll]
      ,t.[AvgLoanBalanceEur]
      ,t.[cust_key]
      ,t.[last_interest_penalities_capitalization_date]
      ,t.[OBA_SUBCLIENT_TYPE_code]

FROM   dbo.LoanInventoryView AS t
CROSS  JOIN sec.fn_current_employee() AS me
JOIN   sec.user_access AS ua
       ON  ua.flex_user_code = me.flex_user_code
       AND ua.report_code    = 'RPT_LOANS'
WHERE  ua.access_level = 'FULL'
   OR (ua.access_level = 'SCOPED' AND EXISTS (
        SELECT 1
        FROM   sec.user_rule_matrix AS m
        WHERE  m.flex_user_code = me.flex_user_code
          AND  m.report_code    = 'RPT_LOANS'

          AND (m.customer_class_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.customer_class_member AS cm
                 WHERE  cm.customer_class_code = m.customer_class_code
                   AND  cm.customer_key = CAST(t.[cust_key] AS VARCHAR(50))))

          AND (m.portfolio_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_LOANS'
                   AND  sv.predicate_type = 'PORTFOLIO_SCOPE'
                   AND  sv.predicate_code = m.portfolio_scope_code
                   AND  sv.member_value   = CAST(t.[Crm_Client_Code] AS VARCHAR(50))))

          AND m.customer_portfolio_scope IS NULL
          AND m.input_user_scope_code    IS NULL
          AND (m.branch_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_LOANS'
                   AND  sv.predicate_type = 'BRANCH_SCOPE'
                   AND  sv.predicate_code = m.branch_scope_code
                   AND  sv.member_value   = CAST(t.[Open_Branch_Code] AS VARCHAR(50))))
   ));


GO
--#END [rpt].[vw_fact_daily_loans_Secured]

--#BEGIN [rpt].[vw_fact_daily_trx_Secured] | VIEW | modified 2026-12-07 16:16:21 | chars 7356 | sha256 F4A921DDDB0BE658F1E874722DEA1B753B59815F2ABCD5F1A0A38097CE579BA2
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO



CREATE     VIEW [rpt].[vw_fact_daily_trx_Secured]
AS
SELECT 
     [reporting_dt]
    ,[input_dt]
    ,[book_dt]
    ,[value_dt]
    ,[initial_dts]
    ,[auth_dts]
    ,[trx_type_id]
    ,[trx_type]
    ,[trx_type_code]
    ,[trx_subtype]
    ,[trx_subtype_code]
    ,[trx_detailed_type]
    ,[trx_detailed_type_code]
    ,[trx_channel]
    ,[trx_code_cbs]
    ,[trx_desc_cbs]
    ,[client_activity]
    ,[client_initiated]
    ,[comm_flag]
    ,[prod_code_cbs]
    ,[prod_desc_cbs]
    ,[trx_module]
    ,[rid_primary_client]
    ,[trx_id]
    ,[trx_id_entry]
    ,[external_trx_id]
    ,[orig_trx_id]
    ,[trx_status]
    ,[trx_desc]
    ,[sec_ref_no]
    ,[cbs_trx_branch_id]
    ,[cbs_trx_branch_name]
    ,[trx_branch_id]
    ,[trx_branch_name]
    ,[trx_branch_region_code]
    ,[trx_branch_region_name]
    ,[trx_amount]
    ,[trx_amount_all]
    ,[pcl_trx_amount]
    ,[trx_amount_all_eod]
    ,[trx_amount_eur]
    ,[pcl_trx_amount_all]
    ,[pcl_trx_amount_eur]
    ,[trx_currency]
    ,[trx_currency_code]
    ,t.[debit_customer_id] AS debit_customer_id
    ,CASE  t.debit_oba_subclient_type_code 
        WHEN '1010' THEN 'STAFF'
        WHEN '1009' THEN 'PRIVATE BANKING'
        ELSE t.[debit_customer_name]
     END AS debit_customer_name
    ,[id_cl_deb]
    ,[crm_managing_id_deb]
    ,[debit_crm_managing_name]
	,[deb_crm_portfolio_type]
    ,[deb_branch_managing_code]
    ,[deb_branch_managing_name]
	,[deb_crm_sector]
    ,CASE  t.debit_oba_subclient_type_code 
        WHEN '1010' THEN 'STAFF'
        WHEN '1009' THEN 'PRIVATE BANKING'
        ELSE t.[debit_account_id]
     END AS debit_account_id
    ,[cbs_debit_acc_branch_id]
    ,[debit_acc_branch_id]
    ,[debit_acc_branch_name]
    ,[debit_amount]
    ,[debit_amount_ALL]
    ,[debit_amount_EUR]
    ,[debit_ccy]
    ,[debit_ccy_code]
    ,t.[credit_customer_id] AS credit_customer_id
    ,CASE t.credit_oba_subclient_type_code 
        WHEN '1010' THEN 'STAFF'
        WHEN '1009' THEN 'PRIVATE BANKING'
        ELSE t.[credit_customer_name]
     END AS credit_customer_name
    ,[id_cl_cr]
    ,[crm_managing_id_cred]
    ,[credit_crm_managing_name]
	,[cred_crm_portfolio_type]
    ,[cred_branch_managing_code]
    ,[cred_branch_managing_name]
    ,[cred_crm_sector]
    ,CASE t.credit_oba_subclient_type_code 
        WHEN '1010' THEN 'STAFF'
        WHEN '1009' THEN 'PRIVATE BANKING'
        ELSE t.[credit_account_id]
     END AS credit_account_id
    ,[cbs_credit_acc_branch_id]
    ,[credit_acc_branch_id]
    ,[credit_acc_branch_name]
    ,[credit_amount]
    ,[credit_amount_ALL]
    ,[credit_amount_EUR]
    ,[credit_ccy]
    ,[credit_ccy_code]
    ,[is_commission]
    ,[commission_fee]
    ,[cbs_commission_fee_all]
    ,[commission_fee_all]
    ,[commission_ccy_code]
    ,[commission_ccy]
    ,[net_amount]
    ,[net_dir]
    ,[is_forex]
    ,[is_preferential_fx_rate]
    ,[fx_rate]
    ,[input_user_id]
    ,[input_user_name]
    ,[valid_user_id]
    ,[valid_user_name]
    ,[is_user_initiated]
    ,[is_user_ho]
    ,[is_cust_activity]
    ,[is_same_cust]
    ,[is_cust_initiated]
    ,[is_card_trx]
    ,[debit_customer_key]
    ,[credit_customer_key]
    ,[debit_account_key]
    ,[credit_account_key]
    ,[input_user_key]
    ,[valid_user_key]
    ,[branch_key]
    ,[primary_client]
    ,[primary_cl_key]
    ,[prim_crm_managing_id]
    ,[prim_cl_id_type]
    ,[debit_otp_mainclient_type_code]
    ,[debit_otp_mainclient_type]
    ,[debit_oba_mainclient_type]
    ,[debit_oba_client_type]
    ,[debit_oba_client_type_code]
    ,[debit_oba_subclient_type]
    ,[debit_oba_mainclient_type_code]
    ,[debit_oba_subclient_type_code]
    ,[credit_otp_mainclient_type_code]
    ,[credit_otp_mainclient_type]
    ,[credit_oba_mainclient_type]
    ,[credit_oba_client_type]
    ,[credit_oba_client_type_code]
    ,[credit_oba_subclient_type]
    ,[credit_oba_mainclient_type_code]
    ,[credit_oba_subclient_type_code]
    ,[pcl_otp_mainclient_type_code]
    ,[pcl_otp_mainclient_type]
    ,[pcl_oba_mainclient_type]
    ,[pcl_oba_client_type]
    ,[pcl_oba_client_type_code]
    ,[pcl_oba_subclient_type]
    ,[pcl_oba_mainclient_type_code]
    ,[pcl_oba_subclient_type_code]
    ,[is_us_on_us]
    ,[is_others_on_us]
    ,[is_us_on_others]
    ,[card_terminal_id]
    ,[card_terminal_key]
    ,[card_trx_country_code]
    ,[card_trx_country]
    ,[card_country_name]
    ,[card_country_retail_risk]
    ,[card_country_corporate_risk]
    ,[card_brand]
    ,[pos_terminal_id]
    ,[atm_cash_gl_account]
    ,[atm_terminal_address]
    ,[merchant_dba_name]
    ,[cash_ordering_customer_id]
	,[cash_ordering_customer_name]
    ,[branch_terminal_id]
    ,[rfid_card_number]
    ,[rfid_card_user]
    ,[counterparty_value_date]
    ,[beneficiary_iban]
    ,[beneficiary_bank_id]
    ,[beneficiary_customer]
    ,[ordering_bank_id]
    ,[ordering_customer]
    ,[ordering_iban]
    ,[correspondent_bank_id]
    ,[creditor_address_1]
    ,[creditor_address_2]
    ,[creditor_address_3]
    ,[creditor_country]
    ,[creditor_country_name]
    ,[creditor_country_all]
    ,[creditor_country_retail_risk]
    ,[creditor_country_corporate_risk]
    ,[debtor_address_1]
    ,[debtor_address_2]
    ,[debtor_address_3]
    ,[debtor_country]
    ,[debtor_country_name]
    ,[debtor_country_all]
    ,[debtor_country_retail_risk]
    ,[debtor_country_corporate_risk]
    ,[charge_bearer]
    ,[charge_fee]
	,[cbs_charge_fee_all]
    ,[charge_fee_all]
    ,[charge_ccy]
    ,[charge_ccy_code]
    ,[is_cross_bordered]
    ,[ordering_bank_name]
    ,[correspondent_bank_name]
    ,[beneficiary_bank_name]
FROM   rpt.vw_fact_daily_trx AS t
CROSS  JOIN sec.fn_current_employee() AS me
JOIN   sec.user_access AS ua
       ON  ua.flex_user_code = me.flex_user_code
       AND ua.report_code    = 'RPT_CTT'
WHERE  ua.access_level = 'FULL'
   OR (ua.access_level = 'SCOPED' AND EXISTS (
        SELECT 1
        FROM   sec.user_rule_matrix AS m
        WHERE  m.flex_user_code = me.flex_user_code
          AND  m.report_code    = 'RPT_CTT'

          AND (m.customer_class_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.customer_class_member AS cm2
                 WHERE  cm2.customer_class_code = m.customer_class_code
                   AND  cm2.customer_key = (CAST(t.[primary_cl_key]  AS VARCHAR(50)))))

          AND (m.portfolio_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_CTT'
                   AND  sv.predicate_type = 'PORTFOLIO_SCOPE'
                   AND  sv.predicate_code = m.portfolio_scope_code
                   AND  sv.member_value = (CAST(t.[prim_crm_managing_id]  AS VARCHAR(50)))))

          AND (m.branch_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_CTT'
                   AND  sv.predicate_type = 'BRANCH_SCOPE'
                   AND  sv.predicate_code = m.branch_scope_code
                   AND  sv.member_value   = CAST(t.[trx_branch_id] AS VARCHAR(50))))

          AND m.input_user_scope_code IS NULL
          AND m.customer_portfolio_scope IS NULL
   ));

GO
--#END [rpt].[vw_fact_daily_trx_Secured]

--#BEGIN [rpt].[vw_retail_risk_vintage_indicators_dashboard_Secured] | VIEW | modified 2026-09-23 11:02:49 | chars 1399 | sha256 EA1C6ACD838EF5A2EC7C863EE7DF57E332EA5F66BC125ABD4AD3E444193C7A9E
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO





CREATE     VIEW [rpt].[vw_retail_risk_vintage_indicators_dashboard_Secured]
AS
SELECT 
		 a.rptdate
		,a.Region
		,a.BranchCode
		,a.BranchName
		,a.Ratio
		,a.Ratio_Type
	  
FROM   rpt.vw_retail_risk_vintage_indicators_dashboard AS a
CROSS  JOIN sec.fn_current_employee() AS me
JOIN   sec.user_access AS ua
       ON  ua.flex_user_code = me.flex_user_code
       AND ua.report_code    = 'RPT_RETAIL_RISK_VINTAGE_INDICATORS_DASHBOARD'
WHERE  ua.access_level = 'FULL'
   OR (ua.access_level = 'SCOPED' AND EXISTS (
        SELECT 1
        FROM   sec.user_rule_matrix AS m
        WHERE  m.flex_user_code = me.flex_user_code
          AND  m.report_code    = 'RPT_RETAIL_RISK_VINTAGE_INDICATORS_DASHBOARD'

          AND m.customer_class_code IS NULL 
          AND m.customer_portfolio_scope IS NULL 
          AND m.portfolio_scope_code IS NULL 
          AND m.input_user_scope_code IS NULL
          
		  AND (m.branch_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_RETAIL_RISK_VINTAGE_INDICATORS_DASHBOARD'
                   AND  sv.predicate_type = 'BRANCH_SCOPE'
                   AND  sv.predicate_code = m.branch_scope_code
                   AND  sv.member_value   = CAST(a.BranchCode AS VARCHAR(50))))
   ));


GO
--#END [rpt].[vw_retail_risk_vintage_indicators_dashboard_Secured]

--#BEGIN [rpt].[vw_retail_risk_vintage_indicators_Secured] | VIEW | modified 2026-09-21 11:29:47 | chars 2279 | sha256 B38759A0580C6284CCAF0424589C7707B03B2C3BF4AC4EB43AF7F6D4D01299C3
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO



CREATE   VIEW [rpt].[vw_retail_risk_vintage_indicators_Secured]
AS
SELECT 
        t.Client
	   ,t.DataDisb
	   ,t.DataInventar
	   ,t.DegaKredi
	   ,t.DegaKrediseKod
	   ,t.DegaKrediseName
	   ,t.Dpd
	   ,t.EomCD
	   ,t.IdKredia
	   ,t.Initial_Disb_Date
	   ,t.KlientId
	   ,t.Monedha
	   ,t.Monthid
	   ,t.OBA_MainProduct_Type
	   ,t.OBA_MainProduct_Type_Code
	   ,t.ObaClientType
	   ,t.ObaMainType
	   ,t.Product_Code
	   ,t.Product_Code_Description
	   ,t.QuarterID
	   ,t.RegionKod
	   ,t.RegionName
	   ,t.RiskIndicator
	   ,t.RptDate
	   ,t.ShumaTranshit
	   ,t.ShumaTranshitKVTotal
	   ,t.YearId
      ,CASE dmc.OBA_SUBCLIENT_TYPE_CODE
            WHEN '1010' THEN 'STAFF'
            WHEN '1009' THEN 'PRIVATE BANKING'
            ELSE t.KlientId
       END AS CustomrId
      ,CASE dmc.OBA_SUBCLIENT_TYPE_CODE
            WHEN '1010' THEN 'STAFF'
            WHEN '1009' THEN 'PRIVATE BANKING'
            ELSE t.Client
       END AS CustomerName
      ,t.flex_user_code
      ,t.[client_id_type]
      ,t.[cl_key]
FROM   rpt.vw_retail_risk_vintage_indicators AS t
LEFT JOIN [ref].[DimMappClient] dmc
    ON dmc.id = t.client_id_type
CROSS  JOIN sec.fn_current_employee() AS me
JOIN   sec.user_access AS ua
       ON  ua.flex_user_code = me.flex_user_code
       AND ua.report_code    = 'RPT_RETAIL_RISK_VINTAGE_INDICATORS'
WHERE  ua.access_level = 'FULL'
   OR (ua.access_level = 'SCOPED' AND EXISTS (
        SELECT 1
        FROM   sec.user_rule_matrix AS m
        WHERE  m.flex_user_code = me.flex_user_code
          AND  m.report_code    = 'RPT_RETAIL_RISK_VINTAGE_INDICATORS'

          AND m.customer_class_code IS NULL

          AND m.customer_portfolio_scope IS NULL 

          AND m.portfolio_scope_code IS NULL 

          AND m.input_user_scope_code IS NULL

          AND (m.branch_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_RETAIL_RISK_VINTAGE_INDICATORS'
                   AND  sv.predicate_type = 'BRANCH_SCOPE'
                   AND  sv.predicate_code = m.branch_scope_code
                   AND  sv.member_value   = CAST(t.DegaKrediseKod AS VARCHAR(50))))
   ));


GO
--#END [rpt].[vw_retail_risk_vintage_indicators_Secured]

--#BEGIN [rpt].[vw_Routing_Secured] | VIEW | modified 2026-10-30 17:18:28 | chars 2645 | sha256 C7AC8D5103C32F77B5908649033BBE595F68E17F358B0FC86572168187539EC8
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO






CREATE   VIEW [rpt].[vw_Routing_Secured]
AS
/* GENERATED BY sec.fn_generate_report_view - DO NOT EDIT BY HAND.
   Regenerate with: EXEC sec.usp_deploy_report_view 'RPT_ROUTING'; */
SELECT 
       [Customer_ID]
      ,[cust_key]
      ,[Customer_Name]
      ,[id_type]
      ,[subtype_code]
      ,[CRM_KAM_Name]
	  ,[CRM_KAM_CODE]
	  ,[OBA_Customer_Type_Code]
      ,[OBA_Customer_Type]
      ,[OBA_Customer_SubType]
      ,[CRM_KAM_Branch_Code]
      ,[CRM_KAM_Branch_Name]
      ,[YEAR]
      ,[Volume_January_ALL]
      ,[Volume_February_ALL]
      ,[Volume_March_ALL]
      ,[Volume_April_ALL]
      ,[Volume_May_ALL]
      ,[Volume_June_ALL]
      ,[Volume_July_ALL]
      ,[Volume_August_ALL]
      ,[Volume_September_ALL]
      ,[Volume_October_ALL]
      ,[Volume_November_ALL]
      ,[Volume_December_ALL]
      ,[Volume_Total_ALL]
      ,[Volume_January_EUR]
      ,[Volume_February_EUR]
      ,[Volume_March_EUR]
      ,[Volume_April_EUR]
      ,[Volume_May_EUR]
      ,[Volume_June_EUR]
      ,[Volume_July_EUR]
      ,[Volume_August_EUR]
      ,[Volume_September_EUR]
      ,[Volume_October_EUR]
      ,[Volume_November_EUR]
      ,[Volume_December_EUR]
      ,[Volume_Total_EUR]
	  ,[trx_subtype]          
	  ,[trx_channel]          
	  ,[OBA_MainClient_Type]  
	  ,[CRM_Portfolio_Type]   
	  
FROM  [tst].[routing_monthly]  AS t
CROSS  JOIN sec.fn_current_employee() AS me
JOIN   sec.user_access AS ua
       ON  ua.flex_user_code = me.flex_user_code
       AND ua.report_code    = 'RPT_ROUTING'
WHERE  ua.access_level = 'FULL'
   OR (ua.access_level = 'SCOPED' AND EXISTS (
        SELECT 1
        FROM   sec.user_rule_matrix AS m
        WHERE  m.flex_user_code = me.flex_user_code
          AND  m.report_code    = 'RPT_ROUTING'

          AND (m.customer_class_code IS NULL OR EXISTS (
                 SELECT 1 
				 FROM sec.customer_class_member AS cm
                 WHERE  cm.customer_class_code = m.customer_class_code
                   AND  cm.customer_key IN (CAST(t.[cust_key] AS VARCHAR(50)))))

          AND  (m.portfolio_scope_code IS NULL OR EXISTS (
                  SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_ROUTING'
                   AND  sv.predicate_type = 'PORTFOLIO_SCOPE'
                   AND  sv.predicate_code = m.portfolio_scope_code
                   AND  sv.member_value = (CAST(t.[crm_kam_code]  AS VARCHAR(50)))))

		  AND m.customer_portfolio_scope IS NULL
          AND m.input_user_scope_code IS NULL
          AND m.branch_scope_code IS NULL
   ));

GO
--#END [rpt].[vw_Routing_Secured]

--#BEGIN [rpt].[vw_TotalLoans3monthsDisb_Secured] | VIEW | modified 2026-09-21 11:29:21 | chars 1846 | sha256 CD82EC7A782403A21B740CD892E9301FF336EC37AB3F148DF0967E449D9FF5F7
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO



CREATE   VIEW [rpt].[vw_TotalLoans3monthsDisb_Secured]
AS
SELECT 
	  CASE dmc.OBA_SUBCLIENT_TYPE_CODE
          WHEN '1010' THEN 'STAFF'
          WHEN '1009' THEN 'PRIVATE BANKING'
          ELSE t.ID_KLIENTI
	   END AS CustomrId
	  ,CASE dmc.OBA_SUBCLIENT_TYPE_CODE
		  WHEN '1010' THEN 'STAFF'
		  WHEN '1009' THEN 'PRIVATE BANKING'
		  ELSE t.EMRI_I_KLIENTIT
	   END AS CustomerName  
	  ,t.CBS_PRODUCT_CODE
	  ,t.DATA_DISBURSIMIT
	  ,t.Dega
	  ,t.IdKredia
	  ,t.Monedha
	  ,t.Product_Code_Description
	  ,t.RptDate
	  ,t.ShumaTranshTotal
	  ,t.ShumaTranshTotalKV
	  ,t.flex_user_code
      ,t.[client_id_type]
      ,t.[cl_key]
FROM   rpt.vw_TotalLoans3monthsDisb AS t
LEFT JOIN [ref].[DimMappClient] dmc
    ON dmc.id = t.client_id_type
CROSS  JOIN sec.fn_current_employee() AS me
JOIN   sec.user_access AS ua
       ON  ua.flex_user_code = me.flex_user_code
       AND ua.report_code    = 'RPT_TOTAL_LOANS_3MONTHS_DISB'
WHERE  ua.access_level = 'FULL'
   OR (ua.access_level = 'SCOPED' AND EXISTS (
        SELECT 1
        FROM   sec.user_rule_matrix AS m
        WHERE  m.flex_user_code = me.flex_user_code
          AND  m.report_code    = 'RPT_TOTAL_LOANS_3MONTHS_DISB'

          AND m.customer_class_code IS NULL 
          AND m.customer_portfolio_scope IS NULL 
          AND m.portfolio_scope_code IS NULL 
          AND m.input_user_scope_code IS NULL
          AND (m.branch_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_TOTAL_LOANS_3MONTHS_DISB'
                   AND  sv.predicate_type = 'BRANCH_SCOPE'
                   AND  sv.predicate_code = m.branch_scope_code
                   AND  sv.member_value   = CAST(t.Dega AS VARCHAR(50))))
   ));


GO
--#END [rpt].[vw_TotalLoans3monthsDisb_Secured]

--#BEGIN [rpt].[vw_trx_summary_daily_Secured] | VIEW | modified 2026-12-22 15:52:30 | chars 3294 | sha256 3F33CDFF50EE920EBDE5E13B8F214D6EAF927D2FF2A44A2167BFC0FD6C780066
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE   VIEW rpt.vw_trx_summary_daily_Secured
AS
SELECT
     s.book_dt
    ,s.cust_role
    ,s.customer_key
    ,s.customer_id
    ,CAST(CASE WHEN m.OBA_SUBCLIENT_TYPE_CODE IN ('1010', '1009') THEN 1 ELSE 0 END AS bit) AS is_masked
    ,CAST(CASE m.OBA_SUBCLIENT_TYPE_CODE
              WHEN '1010' THEN N'STAFF'
              WHEN '1009' THEN N'PRIVATE BANKING'
          END AS nvarchar(50))                                   AS masked_name
    ,s.client_id_type
    ,s.cpty_client_id_type
    ,s.crm_user_code
    ,s.crm_user_name
    ,s.crm_portfolio_type
    ,s.crm_sector_code
    ,s.crm_sector
    ,s.crm_department_code
    ,s.crm_department
    ,s.crm_branch_code
    ,s.trx_type_id
    ,s.trx_status
    ,s.trx_ccy
    ,s.acc_ccy
    ,s.is_same_cust
    ,s.is_forex
    ,s.trx_branch_code
    ,s.trx_region_code
    ,s.acc_branch_code
    ,s.input_user_id
    ,s.input_user_name
    ,s.input_sector_code
    ,s.input_sector
    ,s.input_department_code
    ,s.input_department
    ,s.amt_bucket_eur
    ,s.amt_bucket_all
    ,s.cpty_country_code
    ,s.cpty_bank_code
    ,s.is_cross_border
    ,s.card_brand
    ,s.card_scope
    ,s.atm_terminal_id
    ,s.trx_cnt
    ,s.order_cnt
    ,s.amount
    ,s.amount_all
    ,s.amount_eur
    ,s.trx_amount_all
    ,s.trx_amount_eur
    ,s.max_trx_amount_all
    ,s.max_trx_amount_eur
    ,s.commission_all
    ,s.commission_eur
    ,s.charge_fee_all
FROM   rep.trx_summary_daily AS s
LEFT JOIN (SELECT id, OBA_SUBCLIENT_TYPE_CODE = MAX(OBA_SUBCLIENT_TYPE_CODE)
           FROM ref.DimMappClient
           GROUP BY id) AS m
       ON  m.id = s.client_id_type
CROSS  JOIN sec.fn_current_employee() AS me
JOIN   sec.user_access AS ua
       ON  ua.flex_user_code = me.flex_user_code
       AND ua.report_code    = 'RPT_CTT'
WHERE  ua.access_level = 'FULL'
   OR (ua.access_level = 'SCOPED' AND EXISTS (
        SELECT 1
        FROM   sec.user_rule_matrix AS rm
        WHERE  rm.flex_user_code = me.flex_user_code
          AND  rm.report_code    = 'RPT_CTT'

          AND (rm.customer_class_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.customer_class_member AS cm2
                 WHERE  cm2.customer_class_code = rm.customer_class_code
                   AND  cm2.customer_key = s.rls_cl_key))

          AND (rm.portfolio_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_CTT'
                   AND  sv.predicate_type = 'PORTFOLIO_SCOPE'
                   AND  sv.predicate_code = rm.portfolio_scope_code
                   AND  sv.member_value   = s.rls_crm_code))

          AND (rm.branch_scope_code IS NULL OR EXISTS (
                 SELECT 1
                 FROM   sec.user_scope_value AS sv
                 WHERE  sv.flex_user_code = me.flex_user_code
                   AND  sv.report_code    = 'RPT_CTT'
                   AND  sv.predicate_type = 'BRANCH_SCOPE'
                   AND  sv.predicate_code = rm.branch_scope_code
                   AND  sv.member_value   = CAST(s.trx_branch_code AS VARCHAR(50))))

          AND rm.input_user_scope_code IS NULL
          AND rm.customer_portfolio_scope IS NULL
   ));

GO
--#END [rpt].[vw_trx_summary_daily_Secured]
-- END OF FILE 05_views.sql
--?>