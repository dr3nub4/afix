<?code --
-- FILE 08_external_tables.sql | database DataHub | objects 45 | extracted 2026-12-29 10:43:40
USE [DataHub];
GO

--#BEGIN [dbo].[Client_Detailed_Information] | USER_TABLE | modified 2026-09-01 14:00:11 | chars 556 | sha256 A943715DFA72F4233378F66D119909ECBA4B784F998974E5F200BA6FD5C34DB9
CREATE TABLE [dbo].[Client_Detailed_Information]
(
    [RPT_DATE] date NULL,
    [CUSTOMER_NO] nvarchar(36) NULL,
    [FULL_NAME_COMPANY] nvarchar(420) NULL,
    [NIPT] nvarchar(600) NULL,
    [SEKTORI_EKONOMIK_PUNEDHENESIT_NACE] nvarchar(600) NULL,
    [LEGAL_FORM_OF_COMPANY] nvarchar(600) NULL,
    [CLASIFIC] nvarchar(420) NULL,
    [MOBILE_NUMBER] nvarchar(420) NULL,
    [E_MAIL] nvarchar(1020) NULL,
    [LEGAL_REPRESENTATION] nvarchar(36) NULL,
    [LEGAL_REPRESENTATION_NAME] nvarchar(420) NULL,
    [ADDRESS_OF_COMPANY] nvarchar(1820) NULL
);
GO
--#END [dbo].[Client_Detailed_Information]

--#BEGIN [dbo].[COSTUMER_MAX_TRN_TOTAL_OBLIGATION] | USER_TABLE | modified 2026-08-14 12:44:35 | chars 149 | sha256 7B74AFD8B94EDE0C875D2CC03D2967D2C92C836975A590822E1D4DBA7A7B7C18
CREATE TABLE [dbo].[COSTUMER_MAX_TRN_TOTAL_OBLIGATION]
(
    [RPT_DATE] date NULL,
    [AC_NO] nvarchar(20) NULL,
    [MAX_TRN_DATE] date NULL
);
GO
--#END [dbo].[COSTUMER_MAX_TRN_TOTAL_OBLIGATION]

--#BEGIN [dbo].[DimTDDaily] | USER_TABLE | modified 2026-09-21 15:13:22 | chars 760 | sha256 64BF6058CC04F5D2F92446E35334D649C8163378B1BB8F70FA1AACF0DC037A04
CREATE TABLE [dbo].[DimTDDaily]
(
    [TDId] int IDENTITY(1,1) NOT NULL,
    [RptDate] date NOT NULL,
    [MainType] nvarchar(2) NULL,
    [ProdId] nvarchar(50) NOT NULL,
    [OpenDate] date NULL,
    [RenewalDate] date NULL,
    [MaturityDate] date NULL,
    [CalcDayCount] nvarchar(15) NULL,
    [AutoRollover] nvarchar(1) NULL,
    [IsEscalated] int NULL,
    [TdAmt] numeric(18,2) NULL,
    [TdAmtAll] numeric(18,2) NULL,
    [AccountRate] numeric(12,4) NULL,
    [PeriodNo] int NULL,
    [ProdRateAcc] numeric(12,4) NULL,
    [ProdRateRpt] numeric(12,4) NULL,
    [Tenor] nvarchar(4) NULL,
    [TenorNo] int NULL,
    [AccClass] nvarchar(10) NULL
);
GO
ALTER TABLE [dbo].[DimTDDaily] ADD CONSTRAINT [PK_DimTDDaily_TDId] PRIMARY KEY CLUSTERED ([TDId]);
GO
--#END [dbo].[DimTDDaily]

--#BEGIN [dbo].[FactDepositsDaily] | USER_TABLE | modified 2026-10-29 09:08:27 | chars 2846 | sha256 F60E34858DACDDB71758BCD5AE0146B171D6A634E3A8A64EA052FAD367874F00
CREATE TABLE [dbo].[FactDepositsDaily]
(
    [RowId] bigint IDENTITY(1,1) NOT NULL,
    [RptDate] date NOT NULL,
    [typeprod] nvarchar(20) NULL,
    [MainType] nvarchar(2) NULL,
    [BranchIdOrg] nvarchar(5) NULL,
    [BranchId] nvarchar(5) NULL,
    [ProdId] nvarchar(50) NOT NULL,
    [CcyDigCode] nvarchar(10) NULL,
    [CcyACode] nvarchar(30) NULL,
    [CustomrId] nvarchar(9) NULL,
    [CustomerName] nvarchar(100) NULL,
    [CrmCodeClient] nvarchar(30) NULL,
    [CrmCodeProd] nvarchar(30) NULL,
    [DepositBalance] numeric(19,2) NULL,
    [DepositBalanceAll] numeric(19,2) NULL,
    [DepositBalanceEur] numeric(19,2) NULL,
    [AccruedInterest] numeric(19,2) NULL,
    [AccruedInterestAll] numeric(19,2) NULL,
    [AccruedInterestEur] numeric(19,2) NULL,
    [GLPrincipal] nvarchar(30) NULL,
    [AccountClass] nvarchar(10) NULL,
    [AccountClassDesc] nvarchar(150) NULL,
    [OpenDate] date NULL,
    [InterestRateInv] numeric(12,4) NULL,
    [InterestRate] numeric(12,4) NULL,
    [Autorollover] nvarchar(1) NULL,
    [ProdStatus] nvarchar(10) NULL,
    [IsNew] nvarchar(10) NULL,
    [Production] numeric(19,2) NULL,
    [ProductionAll] numeric(19,2) NULL,
    [DCIndicator] nvarchar(1) NULL,
    [InvAmt] numeric(19,2) NULL,
    [InvAmtAll] numeric(19,2) NULL,
    [ClientTypeId] nvarchar(255) NULL,
    [Typ] nvarchar(20) NULL,
    [ProdIdDelta] nvarchar(25) NULL,
    [FI] nvarchar(1) NULL,
    [GLPrincipalDescription] nvarchar(120) NULL,
    [WalkInd] nvarchar(1) NULL,
    [FCode] nvarchar(10) NULL,
    [ProdTypeId] nvarchar(40) NULL,
    [NoCredit] nvarchar(4) NULL,
    [NoDebit] nvarchar(4) NULL,
    [Dormant] nvarchar(4) NULL,
    [Joint] nvarchar(4) NULL,
    [GLAccrued] nvarchar(10) NULL,
    [GLAccruedDescription] nvarchar(420) NULL,
    [IBAN] nvarchar(420) NULL,
    [AllocatedBranchID] nvarchar(3) NULL,
    [ProductCRMCode] nvarchar(10) NULL,
    [ProductCRMName] nvarchar(100) NULL,
    [GLClass] nvarchar(10) NULL,
    [GLClassDescription] nvarchar(420) NULL,
    [ClKey] int NULL,
    [AccKey] int NULL,
    [BranchKeyOrg] int NULL,
    [BranchKey] int NULL,
    [AllocatedBranchKey] int NULL,
    [CRMKey] int NULL
);
GO
CREATE CLUSTERED INDEX [CIX_FactDepositsDaily_Rpt] ON [dbo].[FactDepositsDaily] ([RptDate], [RowId]) WITH (DATA_COMPRESSION = PAGE);
GO
CREATE NONCLUSTERED INDEX [IX_FactDepositsDaily_Customer_Rpt] ON [dbo].[FactDepositsDaily] ([CustomrId], [RptDate]) WITH (DATA_COMPRESSION = PAGE);
GO
CREATE NONCLUSTERED INDEX [IX_FactDepositsDaily_Rpt_Branch_Prod_Client] ON [dbo].[FactDepositsDaily] ([RptDate], [BranchId], [ProdId], [CrmCodeClient]) INCLUDE ([CustomrId]);
GO
CREATE NONCLUSTERED INDEX [IX_FactDepositsDaily_Rpt_FI_Main_Prod] ON [dbo].[FactDepositsDaily] ([RptDate], [FI], [MainType], [ProdId]) INCLUDE ([BranchId], [CrmCodeClient], [CustomrId]) WITH (DATA_COMPRESSION = PAGE);
GO
--#END [dbo].[FactDepositsDaily]

--#BEGIN [dbo].[FtpLoansAvgBal] | USER_TABLE | modified 2026-10-08 18:19:24 | chars 626 | sha256 4B0E2E9916C792E8066539ACD529FA2AAB1B3C5F661154D094553553725C2D84
CREATE TABLE [dbo].[FtpLoansAvgBal]
(
    [YearId] nvarchar(4) NULL,
    [QuarterName] nvarchar(13) NULL,
    [QuarterId] nvarchar(2) NULL,
    [RptDate] date NULL,
    [ProdID] nvarchar(64) NULL,
    [NrDaysMonth] int NULL,
    [NrDaysQuarter] int NULL,
    [AvgLoanBalance] numeric(38,6) NULL,
    [AvgLoanBalanceAll] numeric(38,6) NULL,
    [AvgLoanBalanceEur] numeric(38,6) NULL,
    [CcyDigCode] nvarchar(30) NULL,
    [CcyCode] nvarchar(30) NULL,
    [interest] float NULL,
    [InterestIncome] float NULL,
    [InterestIncomeAll] float NULL,
    [InterestIncomeEur] float NULL,
    [CustomerId] nvarchar(36) NULL
);
GO
--#END [dbo].[FtpLoansAvgBal]

--#BEGIN [dbo].[Loan_Inventory_Final] | USER_TABLE | modified 2026-12-07 11:49:30 | chars 4498 | sha256 21F5D080325CAD5238A634C9D9404FEC46081B08AF91968A53EA5EA3B0B0C74D
CREATE TABLE [dbo].[Loan_Inventory_Final]
(
    [Region_Code] nvarchar(255) NULL,
    [Region] nvarchar(255) NULL,
    [Open_Branch_Code] nvarchar(255) NULL,
    [Open_Branch] nvarchar(255) NULL,
    [Crm_Branch_Code] nvarchar(12) NULL,
    [Crm_Branch] nvarchar(420) NULL,
    [Crm_Client_Code] nvarchar(600) NULL,
    [Crm_Client] nvarchar(211) NULL,
    [Client_ID] nvarchar(36) NULL,
    [Client] nvarchar(420) NULL,
    [Product_ID] nvarchar(64) NULL,
    [Product_Main_Type] nvarchar(420) NULL,
    [Product_Category] nvarchar(150) NULL,
    [Product_Code] nvarchar(150) NULL,
    [Product_Description] nvarchar(420) NULL,
    [Reporting_Oba_Client_Type] nvarchar(255) NULL,
    [Oba_Main_Type_Code] nvarchar(255) NULL,
    [Oba_Main_Type] nvarchar(255) NULL,
    [Oba_Detailed_Client_Type_Code] nvarchar(255) NULL,
    [Oba_Detailed_Client_Type] nvarchar(255) NULL,
    [Activity_Code] nvarchar(75) NULL,
    [Activity_Sector] nvarchar(105) NULL,
    [Initial_Disb_Date] date NULL,
    [Disb_Date] date NULL,
    [Maturity_Date] date NULL,
    [Currency_Code] nvarchar(30) NULL,
    [Currency] nvarchar(30) NULL,
    [Limit_Approved] numeric(23,4) NULL,
    [Disbursment_Amount] float NULL,
    [Disbursment_Amount_ALL] float NULL,
    [Principal] numeric(23,4) NULL,
    [Principal_ALL] numeric(38,12) NULL,
    [Total_Outstanding] numeric(23,4) NULL,
    [Total_Outstanding_ALL] numeric(38,12) NULL,
    [Group_Id] nvarchar(150) NULL,
    [Group_Name] nvarchar(450) NULL,
    [Total_Overdue] float NULL,
    [Interest_Overdue] float NULL,
    [Principal_Overdue] float NULL,
    [Penalties] money NULL,
    [Status_BOA_Code] nvarchar(max) NULL,
    [Status_BOA] nvarchar(max) NULL,
    [Provisions] nvarchar(max) NULL,
    [Provison_Amount] numeric(38,15) NULL,
    [Loan_Purpose] int NULL,
    [Next_installement_date] date NULL,
    [Days_Overdue] float NULL,
    [Index_Code] nvarchar(max) NULL,
    [Rate_Base] float NULL,
    [Spread] float NULL,
    [Interest] float NULL,
    [Hedged_Unhedged] numeric(9,4) NULL,
    [Restructured] nvarchar(max) NULL,
    [Linked_Collaterals_Value] numeric(38,4) NULL,
    [No_of_Linked_Collaterals] numeric(38,4) NULL,
    [Accrued_Interest] money NULL,
    [Accrued_Interest_ALL] numeric(38,16) NULL,
    [Next_repricing_date] datetime2(7) NULL,
    [Turnover] float NULL,
    [Legal_Action] nvarchar(16) NULL,
    [Original_Account] nvarchar(255) NULL,
    [Old_Id] nvarchar(140) NULL,
    [Old_Account_Id_Ovd] nvarchar(255) NULL,
    [Principal_GL] nvarchar(4000) NULL,
    [Accrued_Interest_GL] nvarchar(4000) NULL,
    [rpt_date] date NULL,
    [MINIMUM_INTERES_RATE] float NULL,
    [Status_BOA_MONTHLY] varchar(255) NULL,
    [ID] varchar(255) NULL,
    [newbsns_dr_lcy] money NULL,
    [accrued_main_int_total] money NULL,
    [accrued_main_int_curr] money NULL,
    [pen_mint] money NULL,
    [pen_int_principal] money NULL,
    [maturity] nvarchar(1) NULL,
    [terms] nvarchar(11) NULL,
    [collateral_value] money NULL,
    [collateral_type] nvarchar(30) NULL,
    [collateral_currency] nvarchar(3) NULL,
    [collateral_description] nvarchar(max) NULL,
    [loan_linked_with_collateral] nvarchar(20) NULL,
    [last_re_evaluation_collateral_value] nvarchar(150) NULL,
    [last_re_evaluation_collateral_date] nvarchar(150) NULL,
    [days_till_next_installment] int NULL,
    [tp] nvarchar(6) NULL,
    [aa] numeric(9,4) NULL,
    [exposure_country] nvarchar(3) NULL,
    [contract_status] nvarchar(40) NULL,
    [VAT] numeric(23,2) NULL,
    [VAT_ALL] numeric(23,2) NULL,
    [Unused_Amount] float NULL,
    [Unused_Amount_ALL] float NULL,
    [Future_Interest] numeric(23,4) NULL,
    [Future_Interest_ALL] numeric(38,12) NULL,
    [FUTURE_INSTALMENT_2M] decimal(38,12) NULL,
    [Open_Branch_Orig] nvarchar(255) NULL,
    [Open_Branch_Code_Orig] nvarchar(255) NULL,
    [cust_key] int NULL,
    [cl_id_type] nvarchar(50) NULL,
    [crm] varchar(20) NULL,
    [branch_key] int NULL,
    [crm_key] int NULL,
    [account_key] int NULL,
    [client_id_type] nvarchar(50) NULL,
    [SLL_flag] nvarchar(420) NULL,
    [OBA_SUBCLIENT_TYPE_CODE] nvarchar(255) NULL,
    [OBA_Product_Type_Code] nvarchar(255) NULL,
    [OBA_Product_Type] nvarchar(255) NULL,
    [OBA_SubProduct_Type_Code] nvarchar(255) NULL,
    [OBA_SubProduct_Type] nvarchar(255) NULL,
    [Repayment_Account] nvarchar(64) NULL,
    [overlimit_start_date] date NULL,
    [overdue_start_date] date NULL,
    [overdue_date] date NULL
) WITH (DATA_COMPRESSION = PAGE);
GO
--#END [dbo].[Loan_Inventory_Final]

--#BEGIN [dbo].[Loan_Inventory_Final_Upload] | USER_TABLE | modified 2026-08-12 11:13:05 | chars 3356 | sha256 3DA831CEAF042565A29BB7B2EF5311B42BB9C08EA82D2D739FF3FC55870B6B6E
CREATE TABLE [dbo].[Loan_Inventory_Final_Upload]
(
    [Region_Code] nvarchar(255) NULL,
    [Region] nvarchar(255) NULL,
    [Open_Branch_Code] nvarchar(255) NULL,
    [Open_Branch] nvarchar(255) NULL,
    [Crm_Branch_Code] nvarchar(12) NULL,
    [Crm_Branch] nvarchar(420) NULL,
    [Crm_Client_Code] nvarchar(600) NULL,
    [Crm_Client] nvarchar(211) NULL,
    [Client_ID] nvarchar(36) NULL,
    [Client] nvarchar(420) NULL,
    [Product_ID] nvarchar(64) NULL,
    [Product_Main_Type] nvarchar(420) NULL,
    [Product_Category] nvarchar(150) NULL,
    [Product_Code] nvarchar(150) NULL,
    [Product_Description] nvarchar(420) NULL,
    [Reporting_Oba_Client_Type] nvarchar(255) NULL,
    [Oba_Main_Type_Code] nvarchar(255) NULL,
    [Oba_Main_Type] nvarchar(255) NULL,
    [Oba_Detailed_Client_Type_Code] nvarchar(255) NULL,
    [Oba_Detailed_Client_Type] nvarchar(255) NULL,
    [Activity_Code] nvarchar(75) NULL,
    [Activity_Sector] nvarchar(105) NULL,
    [Initial_Disb_Date] date NULL,
    [Disb_Date] date NULL,
    [Maturity_Date] date NULL,
    [Currency_Code] nvarchar(30) NULL,
    [Currency] nvarchar(30) NULL,
    [Limit_Approved] numeric(23,4) NULL,
    [Disbursment_Amount] float NULL,
    [Disbursment_Amount_ALL] float NULL,
    [Principal] numeric(23,4) NULL,
    [Principal_ALL] numeric(38,12) NULL,
    [Total_Outstanding] numeric(23,4) NULL,
    [Total_Outstanding_ALL] numeric(38,12) NULL,
    [Group_Id] nvarchar(36) NULL,
    [Group_Name] nvarchar(420) NULL,
    [Total_Overdue] float NULL,
    [Interest_Overdue] float NULL,
    [Principal_Overdue] float NULL,
    [Penalties] money NULL,
    [Status_BOA_Code] nvarchar(max) NULL,
    [Status_BOA] nvarchar(max) NULL,
    [Provisions] nvarchar(max) NULL,
    [Provison_Amount] numeric(38,15) NULL,
    [Loan_Purpose] int NULL,
    [Next_installement_date] date NULL,
    [Days_Overdue] float NULL,
    [Index_Code] nvarchar(max) NULL,
    [Rate_Base] float NULL,
    [Spread] float NULL,
    [Interest] float NULL,
    [Hedged_Unhedged] numeric(9,4) NULL,
    [Restructured] nvarchar(max) NULL,
    [Linked_Collaterals_Value] numeric(38,4) NULL,
    [No_of_Linked_Collaterals] numeric(38,4) NULL,
    [Accrued_Interest] money NULL,
    [Accrued_Interest_ALL] numeric(38,16) NULL,
    [Next_repricing_date] datetime2(7) NULL,
    [Turnover] float NULL,
    [Legal_Action] nvarchar(16) NULL,
    [Original_Account] nvarchar(255) NULL,
    [Old_Id] nvarchar(140) NULL,
    [Old_Account_Id_Ovd] nvarchar(255) NULL,
    [Principal_GL] nvarchar(4000) NULL,
    [Accrued_Interest_GL] nvarchar(4000) NULL,
    [rpt_date] date NULL,
    [MINIMUM_INTERES_RATE] float NULL,
    [Status_BOA_MONTHLY] varchar(255) NULL,
    [ID] varchar(255) NULL,
    [User_id] varchar(255) NULL,
    [Upload_Date] datetime NULL,
    [Prevision_status_BOA] varchar(50) NULL,
    [Status_BOA_Flex_Detailed_Code] varchar(255) NULL,
    [OBA_DetailedProduct_Type] varchar(250) NULL,
    [OTP_Product_Code_Name] varchar(250) NULL,
    [VAT] numeric(38,5) NULL,
    [VAT_ALL] numeric(38,5) NULL,
    [Unused_Amount] numeric(38,4) NULL,
    [Unused_Amount_ALL] numeric(38,4) NULL,
    [Future_Interest] numeric(38,4) NULL,
    [Future_Interest_ALL] numeric(38,4) NULL
);
GO
ALTER TABLE [dbo].[Loan_Inventory_Final_Upload] ADD CONSTRAINT [DF__Loan_Inve__Uploa__1E6F845E] DEFAULT (getdate()) FOR [Upload_Date];
GO
--#END [dbo].[Loan_Inventory_Final_Upload]

--#BEGIN [dbo].[Loan_Repayment_Account] | USER_TABLE | modified 2026-12-04 11:54:52 | chars 249 | sha256 745D8D2A78C332183D041855D9C7ED6EC0D1786240FF17A478617ABE1060E7F7
CREATE TABLE [dbo].[Loan_Repayment_Account]
(
    [ACCOUNT_NUMBER] nvarchar(35) NULL,
    [DR_PROD_AC] nvarchar(20) NULL,
    [CR_PROD_AC] nvarchar(20) NULL,
    [PRODUCT_CATEGORY] nvarchar(20) NULL,
    [USER_DEFINED_STATUS] nvarchar(4) NULL
);
GO
--#END [dbo].[Loan_Repayment_Account]

--#BEGIN [dbo].[M1290HousingRatio] | USER_TABLE | modified 2026-08-19 14:59:58 | chars 213 | sha256 3E96B9DB5F95F5F1F2FE5EBECB2DCC734E21AF858365707CE805457DA2ED7051
CREATE TABLE [dbo].[M1290HousingRatio]
(
    [rptdate] date NULL,
    [Region] nvarchar(50) NULL,
    [BranchCode] nvarchar(255) NULL,
    [BranchName] nvarchar(255) NULL,
    [M1290HousingRatio] float NULL
);
GO
--#END [dbo].[M1290HousingRatio]

--#BEGIN [dbo].[M630CashLoansRatio] | USER_TABLE | modified 2026-08-19 15:11:52 | chars 215 | sha256 6E442F0608EDEE56A063F55C629845637CBD0289E18744C4506D9465826C5109
CREATE TABLE [dbo].[M630CashLoansRatio]
(
    [rptdate] date NULL,
    [Region] nvarchar(50) NULL,
    [BranchCode] nvarchar(255) NULL,
    [BranchName] nvarchar(255) NULL,
    [M630CashLoansRatio] float NULL
);
GO
--#END [dbo].[M630CashLoansRatio]

--#BEGIN [dbo].[M630MSELoansRatio] | USER_TABLE | modified 2026-08-19 15:27:06 | chars 213 | sha256 27F673E7C5C66A1497978483AC485B3F8ABB1A0D13B4B19F4677CF0BAF500AA6
CREATE TABLE [dbo].[M630MSELoansRatio]
(
    [rptdate] date NULL,
    [Region] nvarchar(50) NULL,
    [BranchCode] nvarchar(255) NULL,
    [BranchName] nvarchar(255) NULL,
    [M630MSELoansRatio] float NULL
);
GO
--#END [dbo].[M630MSELoansRatio]

--#BEGIN [dbo].[OverrideCashLoansRate] | USER_TABLE | modified 2026-08-19 16:10:14 | chars 220 | sha256 88CF0C0801A8FA14710C89232319534AA87DBF435D05F13838F484710122928C
CREATE TABLE [dbo].[OverrideCashLoansRate]
(
    [rptdate] date NULL,
    [Region] nvarchar(50) NULL,
    [BranchCode] nvarchar(255) NULL,
    [BranchName] nvarchar(50) NULL,
    [OverrideCashLoansRate] float NULL
);
GO
--#END [dbo].[OverrideCashLoansRate]

--#BEGIN [dbo].[PISecuredOverrideRate ] | USER_TABLE | modified 2026-08-19 15:58:04 | chars 221 | sha256 BA2E9C15BA825B78BA26CEE61D760BA47653335BC25414DA4CEA311F8C2C98DC
CREATE TABLE [dbo].[PISecuredOverrideRate ]
(
    [rptdate] date NULL,
    [Region] nvarchar(50) NULL,
    [BranchCode] nvarchar(255) NULL,
    [BranchName] nvarchar(50) NULL,
    [PISecuredOverriderate] float NULL
);
GO
--#END [dbo].[PISecuredOverrideRate ]

--#BEGIN [dbo].[retail_pro_vsb_clients_his_flex] | USER_TABLE | modified 2026-12-14 13:05:01 | chars 3577 | sha256 06885506687D01C74285003A79B676E0FB49B6856FDC694AD14A18D99C270A38
CREATE TABLE [dbo].[retail_pro_vsb_clients_his_flex]
(
    [NRP] nvarchar(36) NULL,
    [DEGA_CODE] nvarchar(12) NULL,
    [CRM_CODE] nvarchar(600) NULL,
    [DEGA_CRM] nvarchar(12) NULL,
    [CRM_NAME] nvarchar(872) NULL,
    [EMRI] nvarchar(420) NULL,
    [DT_HAPJE] date NULL,
    [CLIENT_CATEGORY] nvarchar(420) NULL,
    [SEGMENTI] nvarchar(420) NULL,
    [TIPI_KLIENTIT] nvarchar(255) NULL,
    [CUSTOMER_CATEGORY] nvarchar(420) NULL,
    [CEL] nvarchar(4000) NULL,
    [PROFESIONI] nvarchar(420) NULL,
    [GJINIA] nvarchar(4) NULL,
    [STATUS] nvarchar(32) NULL,
    [ARSIMI] nvarchar(32) NULL,
    [AKTIVITETI] nvarchar(420) NULL,
    [BURIM_ARDHURAVE] nvarchar(32) NULL,
    [DATELINDJA] datetime2(7) NULL,
    [MOSHA] float NULL,
    [VENDELINDJA] nvarchar(12) NULL,
    [TRANSACTION_1_MONTHS] float NULL,
    [TRANSACTION_6_MONTHS] float NULL,
    [TRANSACTION_6_MONTHS_CR] float NULL,
    [TRANSACTION_6_MONTHS_DR] float NULL,
    [CLI_INTERNAL_TRANSACTION_1_MONTHS] float NULL,
    [CLI_INTERNAL_TRANSACTION_6_MONTHS] float NULL,
    [POS_TRANSACTION] int NULL,
    [POS] nvarchar(32) NULL,
    [LOAN_STATUS] nvarchar(255) NULL,
    [LOANS_PERFORMING] nvarchar(14) NULL,
    [TOT_LOAN_PRODUCTS] int NULL,
    [USED_OVD] int NULL,
    [UNUSED_OVD] int NULL,
    [LOANS] int NULL,
    [TOTAL_CARDS] int NULL,
    [CARD_STATUS] nvarchar(200) NULL,
    [CARDS_PERFORMING] nvarchar(14) NULL,
    [CARDS_USED_CREDIT] int NULL,
    [CARDS_UNUSED_CREDIT] int NULL,
    [AVG_AMOUNT_EUR] numeric(38,6) NULL,
    [balanca_eur] numeric(38,9) NULL,
    [total_deposits_products] int NULL,
    [CA] int NULL,
    [SA] int NULL,
    [TD] int NULL,
    [NR_LC_LG] int NULL,
    [CIF_STATUS] nvarchar(6) NULL,
    [TOT_OPEN_PRODUCTS] int NULL,
    [K1_INDIVID] int NULL,
    [K2_INDIVID] int NULL,
    [K3_INDIVID] int NULL,
    [K1_VSB_PRO] int NULL,
    [K2_VSB_PRO] int NULL,
    [K3_VSB_PRO] int NULL,
    [K4_VSB_PRO] int NULL,
    [K1_BUSINESS] int NULL,
    [K2_BUSINESS] int NULL,
    [K3_BUSINESS] int NULL,
    [K4_BUSINESS] int NULL,
    [OBA_CLIENT_TYPE_CODE_L3] nvarchar(255) NULL,
    [OBA_CLIENT_TYPE_L3] nvarchar(255) NULL,
    [CUSTOMER_NO] nvarchar(80) NULL,
    [F_RETAIL_CLIENT] int NULL,
    [F_KLIENTI_NON_RETAIL_PRO_VSB] int NULL,
    [F_KLIENTI_BUSINESS] int NULL,
    [F_KLIENTI_AKTIV_INDIVID] int NULL,
    [F_KLIENTI_AKTIV_PRO_VSB] int NULL,
    [F_KLIENTI_AKTIV_BUSINESS] int NULL,
    [MAX_TRN_DATE] date NULL,
    [nr_tranx] int NULL,
    [OBA_CLIENT_TYPE_CODE_L2] nvarchar(255) NULL,
    [OBA_CLIENT_TYPE_L2] nvarchar(255) NULL,
    [Branch_Name] nvarchar(255) NULL,
    [OTP_CLIENT_BUSINESS_SEGMENT_CODE] nvarchar(255) NULL,
    [OTP_CLIENT_BUSINESS_SEGMENT] nvarchar(255) NULL,
    [NR_DEBIT_CARDS] nvarchar(12) NULL,
    [NRP_DELTA] nvarchar(80) NULL,
    [rpt_date] nvarchar(10) NULL,
    [CUSTOMER_CATEGORY_MAPPED] nvarchar(105) NULL,
    [LAST_TRN_DT] date NULL,
    [ClientTypeId] nvarchar(161) NULL,
    [AVG_AMOUNT_All] numeric(38,6) NULL,
    [balanca_all] numeric(38,6) NULL,
    [Primary_Client] int NULL
);
GO
CREATE CLUSTERED INDEX [CIX_ActiveClient_Rpt] ON [dbo].[retail_pro_vsb_clients_his_flex] ([rpt_date]);
GO
CREATE NONCLUSTERED INDEX [CIX_ActiveClient_Customer_Flag_Rpt] ON [dbo].[retail_pro_vsb_clients_his_flex] ([rpt_date], [F_RETAIL_CLIENT], [F_KLIENTI_NON_RETAIL_PRO_VSB], [F_KLIENTI_BUSINESS], [F_KLIENTI_AKTIV_INDIVID], [F_KLIENTI_AKTIV_PRO_VSB], [F_KLIENTI_AKTIV_BUSINESS]) INCLUDE ([NRP]);
GO
CREATE NONCLUSTERED INDEX [CIX_ActiveClient_Customer_Rpt] ON [dbo].[retail_pro_vsb_clients_his_flex] ([NRP], [rpt_date]);
GO
--#END [dbo].[retail_pro_vsb_clients_his_flex]

--#BEGIN [dbo].[RiskVintageIndicator] | USER_TABLE | modified 2026-08-19 12:42:49 | chars 996 | sha256 AD683784CBB596D1AB848DF7F7CB111DB35214DAAA77CF7D159C48C2A4882CD4
CREATE TABLE [dbo].[RiskVintageIndicator]
(
    [YearId] int NULL,
    [QuarterID] nvarchar(11) NULL,
    [Monthid] int NULL,
    [RptDate] date NULL,
    [EomCD] date NULL,
    [IdKredia] nvarchar(255) NULL,
    [Monedha] nvarchar(255) NULL,
    [DegaKredi] nvarchar(255) NULL,
    [ShumaTranshit] float NULL,
    [ShumaTranshitKVTotal] float NULL,
    [RegionKod] nvarchar(255) NULL,
    [RegionName] nvarchar(255) NULL,
    [DegaKrediseKod] nvarchar(255) NULL,
    [DegaKrediseName] nvarchar(255) NULL,
    [KlientId] nvarchar(36) NULL,
    [Product_Code] nvarchar(255) NULL,
    [Product_Code_Description] nvarchar(255) NULL,
    [OBA_MainProduct_Type_Code] nvarchar(255) NULL,
    [OBA_MainProduct_Type] nvarchar(255) NULL,
    [ObaClientType] nvarchar(255) NULL,
    [ObaMainType] nvarchar(255) NULL,
    [Dpd] float NULL,
    [DataInventar] date NULL,
    [DataDisb] date NULL,
    [RiskIndicator] nvarchar(3) NULL,
    [Initial_Disb_Date] date NULL,
    [Client] nvarchar(200) NULL
);
GO
--#END [dbo].[RiskVintageIndicator]

--#BEGIN [dbo].[SensitiveStockRatio] | USER_TABLE | modified 2026-08-19 16:33:05 | chars 225 | sha256 DEF59F7F81C7C3E2284076A42EECCD04F60077254AFBC0D3BB877DBE502F8F86
CREATE TABLE [dbo].[SensitiveStockRatio]
(
    [rptdate] date NULL,
    [region] nvarchar(50) NULL,
    [BranchCode] nvarchar(255) NULL,
    [BranchName] nvarchar(255) NULL,
    [SensitiveStockRatio] numeric(38,6) NULL
);
GO
--#END [dbo].[SensitiveStockRatio]

--#BEGIN [dbo].[Syndicated_Loans] | USER_TABLE | modified 2026-11-03 16:58:19 | chars 218 | sha256 7ED2CA0C7C629AF6AD3E162CE6A74347E76852250D3BE39C1031C70DDF0D0D1C
CREATE TABLE [dbo].[Syndicated_Loans]
(
    [ACCOUNT_NUMBER] nvarchar(35) NULL,
    [CUSTOMER_TYPE] nvarchar(1) NULL,
    [PRODUCT_CODE] nvarchar(4) NULL,
    [SLL_ID] int NULL,
    [LOV_DESC] nvarchar(420) NULL
);
GO
--#END [dbo].[Syndicated_Loans]

--#BEGIN [dbo].[TotalLoans3monthsDisb] | USER_TABLE | modified 2026-08-19 15:35:44 | chars 454 | sha256 7D19B4EDB87AEB078011BD59A8FB6ED29C3B37D685F4576F91498610B4209F98
CREATE TABLE [dbo].[TotalLoans3monthsDisb]
(
    [RptDate] date NULL,
    [Dega] nvarchar(255) NULL,
    [IdKredia] nvarchar(255) NULL,
    [CBS_PRODUCT_CODE] nvarchar(255) NULL,
    [Monedha] nvarchar(255) NULL,
    [ShumaTranshTotal] float NULL,
    [ShumaTranshTotalKV] float NULL,
    [EMRI_I_KLIENTIT] nvarchar(200) NULL,
    [DATA_DISBURSIMIT] date NULL,
    [Product_Code_Description] nvarchar(200) NULL,
    [ID_KLIENTI] nvarchar(200) NULL
);
GO
--#END [dbo].[TotalLoans3monthsDisb]

--#BEGIN [ref].[bic_codes] | USER_TABLE | modified 2026-09-24 11:13:35 | chars 223 | sha256 7CE3BB925BAA4D4FFE3D477618F7FA85AC1D2DC1E3D45337FE8F4E6891DD83A4
CREATE TABLE [ref].[bic_codes]
(
    [BIC_CODE] varchar(20) NULL,
    [BANK_NAME] varchar(200) NULL,
    [BANK_ADDRESS1] varchar(200) NULL,
    [BANK_ADDRESS2] varchar(200) NULL,
    [BANK_ADDRESS3] varchar(200) NULL
);
GO
--#END [ref].[bic_codes]

--#BEGIN [ref].[branches] | USER_TABLE | modified 2026-10-12 14:53:00 | chars 1404 | sha256 204A893DA2D20190C2BFA2845EE9E4D598360D8F1CF8B6F2AD56ACAFAC0A7F6F
CREATE TABLE [ref].[branches]
(
    [branch_key] int IDENTITY(1,1) NOT NULL,
    [branch_code] varchar(6) NOT NULL,
    [branch_name] varchar(100) NULL,
    [region_code] varchar(10) NULL,
    [region_name] varchar(100) NULL,
    [branch_add1] varchar(250) NULL,
    [branch_add2] varchar(250) NULL,
    [branch_add3] varchar(250) NULL,
    [transferred_branch_code] varchar(6) NULL,
    [transferred_branch_name] nvarchar(100) NULL,
    [record_status] char(1) NOT NULL,
    [creation_user] varchar(20) NULL,
    [creation_dt] date NULL,
    [validation_user] varchar(20) NULL,
    [validation_dt] date NULL,
    [modified_by] varchar(20) NULL,
    [modified_dt] date NULL,
    [mod_auth_user] varchar(20) NULL,
    [mod_auth_dt] date NULL,
    [mod_no] int NULL,
    [effective_from] date NOT NULL,
    [effective_to] date NOT NULL,
    [is_current] bit NOT NULL,
    [load_dts] datetime2(3) NOT NULL,
    [update_dts] datetime2(3) NULL,
    [row_hash] varbinary(32) NULL,
    [update_hash] int NULL
);
GO
ALTER TABLE [ref].[branches] ADD CONSTRAINT [PK_ref_branches] PRIMARY KEY CLUSTERED ([branch_key]);
GO
CREATE NONCLUSTERED INDEX [IX_ref_branches_code_range] ON [ref].[branches] ([branch_code], [effective_from], [effective_to]) INCLUDE ([branch_key], [record_status]);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_ref_branches_current] ON [ref].[branches] ([branch_code]) WHERE ([is_current]=(1));
GO
--#END [ref].[branches]

--#BEGIN [ref].[country] | USER_TABLE | modified 2026-12-23 10:47:34 | chars 861 | sha256 6AD09CA3E38CB79D94A6A405FBB25BFD07B64A850F5D632CC37E5987A44B3FA3
CREATE TABLE [ref].[country]
(
    [country] nvarchar(255) NULL,
    [country_all] nvarchar(255) NULL,
    [country_code] nvarchar(255) NULL,
    [alpha2_code] nvarchar(255) NULL,
    [alpha3_code] nvarchar(255) NULL,
    [region] nvarchar(255) NULL,
    [retail_risk] nvarchar(255) NULL,
    [corporate_risk] nvarchar(255) NULL,
    [correspondent_banks_risks] nvarchar(255) NULL,
    [offshore] bit NULL,
    [fatf_flag] bit NULL,
    [fccr] nvarchar(255) NULL,
    [permitted_high_risk_flag] bit NULL,
    [high_tf_risk_flag] bit NULL,
    [reputational_sanctions_flag] bit NULL,
    [EU] bit NULL,
    [EEA] bit NULL,
    [tax_haven_flag] bit NULL,
    [terroristhaven_flag] bit NULL,
    [monitored_flag] bit NULL,
    [is_member] bit NULL
);
GO
ALTER TABLE [ref].[country] ADD CONSTRAINT [DF__country__is_memb__31583BA0] DEFAULT ((0)) FOR [is_member];
GO
--#END [ref].[country]

--#BEGIN [ref].[Currency] | USER_TABLE | modified 2026-08-11 13:49:44 | chars 256 | sha256 BF0097319E6A744AC0D146029DB5E496230FA54EB989D28787EB7F09C52C9EDA
CREATE TABLE [ref].[Currency]
(
    [Ccy_ID] int NOT NULL,
    [Ccy_Digit_Code] nvarchar(10) NOT NULL,
    [Ccy_Code] nvarchar(30) NULL,
    [Ccy_Name_AL] nvarchar(100) NULL,
    [Ccy_Name_EN] nvarchar(100) NULL,
    [Ccy_Code_CBS] nvarchar(30) NULL
);
GO
--#END [ref].[Currency]

--#BEGIN [ref].[date] | USER_TABLE | modified 2026-07-29 11:31:31 | chars 1202 | sha256 D75B2B268A5BFC9CC6EF53B36466B760822DBC09C2902198AC458BAAF775FA05
CREATE TABLE [ref].[date]
(
    [DateKey] int NULL,
    [DateId] date NOT NULL,
    [DayOfWeek] int NULL,
    [WeekDayName] nvarchar(10) NULL,
    [WeekDayName_Short] nvarchar(3) NULL,
    [DayOfMonth] int NULL,
    [DayOfYear] int NULL,
    [WeekOfMonth] int NULL,
    [WeekOfYear] int NULL,
    [MonthId] int NULL,
    [MonthName] nvarchar(10) NULL,
    [MonthNameShort] nvarchar(3) NULL,
    [QuarterId] int NULL,
    [QuarterName] nvarchar(10) NULL,
    [YearId] int NULL,
    [YYYYMM] int NULL,
    [YYYYM] int NULL,
    [MonthYear] nvarchar(10) NULL,
    [IsWeekend] smallint NULL,
    [IsBoW] smallint NULL,
    [IsBoWWorkDay] smallint NULL,
    [IsEoW] smallint NULL,
    [IsEoWWorkDay] smallint NULL,
    [IsBoM] smallint NULL,
    [IsBoMWorkDay] smallint NULL,
    [IsEoM] smallint NULL,
    [IsEoMWorkDay] smallint NULL,
    [IsWorkDay] smallint NULL,
    [IsHoliday] smallint NULL,
    [HolidayName] nvarchar(30) NULL,
    [FirstDateofYear] date NULL,
    [LastDateofYear] date NULL,
    [FirstDateofQuater] date NULL,
    [LastDateofQuater] date NULL,
    [FirstDateofMonth] date NULL,
    [LastDateofMonth] date NULL,
    [FirstDateofWeek] date NULL,
    [LastDateofWeek] date NULL
);
GO
--#END [ref].[date]

--#BEGIN [ref].[DimMappClient] | USER_TABLE | modified 2026-11-09 09:47:27 | chars 1627 | sha256 BC0A7F783BE358EC8B977C10C16F64E6E721124F994596D03F1EFA082E50C4E7
CREATE TABLE [ref].[DimMappClient]
(
    [ID] nvarchar(255) NULL,
    [CBS_CUSTOMER_TYPE] nvarchar(255) NULL,
    [CBS_CUSTOMER_TYPE_DESC] nvarchar(255) NULL,
    [CBS_CUSTOMER_CATEGORY] nvarchar(255) NULL,
    [CBS_CUSTOMER_CATEGORY_DESC] nvarchar(255) NULL,
    [CBS_GROUP_SEGMENT_CODE] nvarchar(255) NULL,
    [CBS_GROUP_SEGMENT_DESC] nvarchar(255) NULL,
    [OBA_MAINCLIENT_TYPE_CODE] nvarchar(255) NULL,
    [OBA_MAINCLIENT_TYPE] nvarchar(255) NULL,
    [OBA_CLIENT_TYPE_CODE] nvarchar(255) NULL,
    [OBA_CLIENT_TYPE] nvarchar(255) NULL,
    [OBA_SUBCLIENT_TYPE_CODE] nvarchar(255) NULL,
    [OBA_SUBCLIENT_TYPE] nvarchar(255) NULL,
    [OBA_DETALIEDCLIENT_TYPE_CODE] nvarchar(255) NULL,
    [OBA_DETALIEDCLIENT_TYPE] nvarchar(255) NULL,
    [OBA_LINE_OF_BUSINESS_CODE] nvarchar(255) NULL,
    [OBA_LINE_OF_BUSINESS] nvarchar(255) NULL,
    [OTP_CLIENT_BASEL_SEGMENT_CODE] nvarchar(255) NULL,
    [OTP_BASEL_SEGMENT_CODE] nvarchar(5) NULL,
    [OTP_CLIENT_BASEL_SEGMENT] nvarchar(255) NULL,
    [OTP_CLIENT_BUSINESS_SEGMENT_CODE] nvarchar(255) NULL,
    [OTP_BUSINESS_SEGMENT_CODE] nvarchar(5) NULL,
    [OTP_CLIENT_BUSINESS_SEGMENT] nvarchar(255) NULL,
    [OTP_FINREP_SECTOR] nvarchar(255) NULL,
    [OTP_LINE_OF_BUSINESS_CODE] nvarchar(255) NULL,
    [OTP_LINE_OF_BUSINESS] nvarchar(255) NULL,
    [OTP_LOCAL_LINE_OF_BUSINESS_CODE] nvarchar(255) NULL,
    [OTP_LOCAL_LINE_OF_BUSINESS] nvarchar(255) NULL,
    [OTP_MAIN_CLIENT_TYPE_CODE] nvarchar(255) NULL,
    [OTP_MAIN_CLIENT_TYPE] nvarchar(255) NULL,
    [OTP_REPORTING_CLIENT_TYPE_CODE] nvarchar(255) NULL,
    [OTP_REPORTING_CLIENT_TYPE] nvarchar(255) NULL
);
GO
--#END [ref].[DimMappClient]

--#BEGIN [ref].[DimMappDeposits] | USER_TABLE | modified 2026-08-24 08:58:30 | chars 1487 | sha256 2D1398711619BF48DA1F8B5D38A91EA4A85CC446410CB6BDDF977E14F2E3624F
CREATE TABLE [ref].[DimMappDeposits]
(
    [ID] nvarchar(255) NULL,
    [IDOld] nvarchar(255) NULL,
    [CBS_MODULE] nvarchar(255) NULL,
    [CBS_MODULE_DESC] nvarchar(255) NULL,
    [CBS_PRODUCT_GROUP] nvarchar(255) NULL,
    [CBS_PRODUCT_GROUP_DESCRIPTION] nvarchar(255) NULL,
    [CBS_PRODUCT_CODE] nvarchar(255) NULL,
    [CBS_PRODUCT_DESCRIPTION] nvarchar(255) NULL,
    [CBS_PRODUCT_TYPE] nvarchar(255) NULL,
    [CBS_PRODUCT_CATEGORY] nvarchar(255) NULL,
    [OBA_MainClient_Type_Code] nvarchar(255) NULL,
    [OBA_MainClient_Type] nvarchar(255) NULL,
    [OBA_Client_Type_Code] nvarchar(255) NULL,
    [OBA_Client_Type] nvarchar(255) NULL,
    [OBA_SubClient_Type_Code] nvarchar(255) NULL,
    [OBA_SubClient_Type] nvarchar(255) NULL,
    [OBA_TB_Product_Code] nvarchar(255) NULL,
    [OBA_TB_Product] nvarchar(255) NULL,
    [OBA_MainProduct_Type_Code] nvarchar(255) NULL,
    [OBA_MainProduct_Type] nvarchar(255) NULL,
    [Net_Code] nvarchar(255) NULL,
    [Net_Type] nvarchar(255) NULL,
    [OTP_BUSINESS_SEGMENT_CODE] nvarchar(255) NULL,
    [OTP_BUSINESS_SEGMENT] nvarchar(255) NULL,
    [Product_Code_Full] nvarchar(255) NULL,
    [Product_Code] nvarchar(255) NULL,
    [Product_Code_Description] nvarchar(255) NULL,
    [Prod_Name_Code] nvarchar(255) NULL,
    [Product_Name] nvarchar(255) NULL,
    [Product_Group_Code] nvarchar(255) NULL,
    [Product_group] nvarchar(255) NULL,
    [Active_Client_Code] nvarchar(255) NULL,
    [Active_Client] nvarchar(255) NULL
);
GO
--#END [ref].[DimMappDeposits]

--#BEGIN [ref].[DimMappLoans] | USER_TABLE | modified 2026-12-02 16:17:53 | chars 2327 | sha256 E1FADAE2EFB1F67AC2FA67D8B110988C7D18AAB39056CB8D9FE39A5EB6A79051
CREATE TABLE [ref].[DimMappLoans]
(
    [ID] nvarchar(255) NULL,
    [IDOld] nvarchar(255) NULL,
    [CBS_MODULE] nvarchar(255) NULL,
    [CBS_MODULE_DESC] nvarchar(255) NULL,
    [CBS_PRODUCT_GROUP] nvarchar(255) NULL,
    [CBS_PRODUCT_GROUP_DESCRIPTION] nvarchar(255) NULL,
    [CBS_PRODUCT_CODE] nvarchar(255) NULL,
    [CBS_PRODUCT_DESCRIPTION] nvarchar(255) NULL,
    [CBS_PRODUCT_TYPE] nvarchar(255) NULL,
    [CBS_PRODUCT_CATEGORY] nvarchar(255) NULL,
    [OBA_MainClient_Type_Code] nvarchar(255) NULL,
    [OBA_MainClient_Type] nvarchar(255) NULL,
    [OBA_Client_Type_Code] nvarchar(255) NULL,
    [OBA_Client_Type] nvarchar(255) NULL,
    [OBA_SubClient_Type_Code] nvarchar(255) NULL,
    [OBA_SubClient_Type] nvarchar(255) NULL,
    [OBA_TB_Product_Code] nvarchar(255) NULL,
    [OBA_TB_Product] nvarchar(255) NULL,
    [OBA_MainProduct_Type_Code] nvarchar(255) NULL,
    [OBA_MainProduct_Type] nvarchar(255) NULL,
    [OBA_Product_Type_Code] nvarchar(255) NULL,
    [OBA_Product_Type] nvarchar(255) NULL,
    [OBA_SubProduct_Type_Code] nvarchar(255) NULL,
    [OBA_SubProduct_Type] nvarchar(255) NULL,
    [OBA_DetailedProduct_Type_Code] nvarchar(255) NULL,
    [OBA_DetailedProduct_Type] nvarchar(255) NULL,
    [Net_Code] nvarchar(255) NULL,
    [Net_Type] nvarchar(255) NULL,
    [OTP_BUSINESS_SEGMENT_CODE] nvarchar(255) NULL,
    [OTP_BUSINESS_SEGMENT] nvarchar(255) NULL,
    [Product_Code_Full] nvarchar(255) NULL,
    [Product_Code] nvarchar(255) NULL,
    [Product_Code_Description] nvarchar(255) NULL,
    [Prod_Name_Code] nvarchar(255) NULL,
    [Product_Name] nvarchar(255) NULL,
    [Product_purpose_code] nvarchar(255) NULL,
    [Product_Purpose] nvarchar(255) NULL,
    [Payment_cycle_type_code] nvarchar(255) NULL,
    [Payment_cycle_type] nvarchar(255) NULL,
    [Product_Group_Code] nvarchar(255) NULL,
    [Product_Group] nvarchar(255) NULL,
    [Active_Client_Code] nvarchar(255) NULL,
    [Active_Client] nvarchar(255) NULL,
    [CREDIT_CONVERSION_FACTOR_CATEGORY] nvarchar(255) NULL,
    [OTP_GL_OnBalExp] nvarchar(255) NULL,
    [OTP_GL_OnBalProv] nvarchar(255) NULL,
    [OTP_GL_OffBalExp] nvarchar(255) NULL,
    [OTP_GL_OffBalProv] nvarchar(255) NULL,
    [Secured] nvarchar(1) NULL,
    [OTP_GL_Interests_Income_Expense] nvarchar(255) NULL,
    [Partner_ID_Name] nvarchar(255) NULL
);
GO
--#END [ref].[DimMappLoans]

--#BEGIN [ref].[FactExRates] | USER_TABLE | modified 2026-08-07 09:58:48 | chars 301 | sha256 8A680BD11139DF6657FE9D51595F234DB8024AFD30236D0D7FBA77ABCED2A655
CREATE TABLE [ref].[FactExRates]
(
    [RptDate] date NULL,
    [CcyDigCode] nvarchar(10) NULL,
    [CcyACode] nvarchar(30) NULL,
    [CcyCode] nvarchar(30) NULL,
    [AllRate] numeric(20,4) NULL,
    [EurRate] numeric(20,4) NULL,
    [UsdRate] numeric(20,4) NULL,
    [RptDateSource] date NULL
);
GO
--#END [ref].[FactExRates]

--#BEGIN [ref].[trx_type_rid] | USER_TABLE | modified 2026-11-13 12:13:28 | chars 943 | sha256 F229A513752A597B87B8334B789204511292A781AE29300A522945D2E2B10FF6
CREATE TABLE [ref].[trx_type_rid]
(
    [id] nvarchar(255) NULL,
    [trx_type_code] nvarchar(255) NULL,
    [trx_type] nvarchar(255) NULL,
    [trx_subtype_code] nvarchar(255) NULL,
    [trx_subtype] nvarchar(255) NULL,
    [trx_detailed_type_code] nvarchar(255) NULL,
    [trx_detailed_type] nvarchar(255) NULL,
    [channel] nvarchar(255) NULL,
    [module] nvarchar(255) NULL,
    [trx_code_cbs] nvarchar(255) NULL,
    [trx_desc_cbs] nvarchar(255) NULL,
    [prod_code_cbs] nvarchar(255) NULL,
    [prod_desc_cbs] nvarchar(255) NULL,
    [additonal_code_cbs] nvarchar(255) NULL,
    [additional_desc_cbs] nvarchar(max) NULL,
    [fixed_additonal] nvarchar(255) NULL,
    [client_activity] bit NULL,
    [client_initiated] bit NULL,
    [comm_flag] bit NULL,
    [primary_client] nvarchar(255) NULL,
    [detailed_description] nvarchar(max) NULL
);
GO
CREATE UNIQUE CLUSTERED INDEX [CIX_trx_type_rid_id] ON [ref].[trx_type_rid] ([id]);
GO
--#END [ref].[trx_type_rid]

--#BEGIN [ref].[user_rel] | USER_TABLE | modified 2026-11-13 12:11:56 | chars 190 | sha256 6D2B3A5AAF5F33E5779F5F86CB8856352EF4C6DD0AC426C82FC56E684E36F68A
CREATE TABLE [ref].[user_rel]
(
    [flex_user_code] varchar(60) NULL,
    [old_id] nvarchar(60) NULL
);
GO
CREATE NONCLUSTERED INDEX [IX_user_rel_old_id] ON [ref].[user_rel] ([old_id]);
GO
--#END [ref].[user_rel]

--#BEGIN [rep].[dim_atm] | USER_TABLE | modified 2026-11-16 09:15:00 | chars 1357 | sha256 A9288F9E31F86E13B47F7C43CA5B23759220E39F8AFF3211E101C32284794995
CREATE TABLE [rep].[dim_atm]
(
    [atm_key] int IDENTITY(1,1) NOT NULL,
    [atm_id] nvarchar(64) NOT NULL,
    [branch_code] nvarchar(12) NOT NULL,
    [cash_gl_account] nvarchar(80) NOT NULL,
    [terminal_address] nvarchar(420) NULL,
    [record_status] nvarchar(4) NOT NULL,
    [auth_status] nvarchar(4) NOT NULL,
    [channel] nvarchar(12) NOT NULL,
    [intelligent_deposit_flag] nvarchar(4) NOT NULL,
    [atm_offsite_flag] varchar(12) NOT NULL,
    [atm_owner] varchar(12) NOT NULL,
    [creation_user] nvarchar(48) NOT NULL,
    [creation_dt] date NOT NULL,
    [validation_user] nvarchar(50) NOT NULL,
    [validation_dt] date NOT NULL,
    [modified_by] nvarchar(48) NULL,
    [modified_dt] date NULL,
    [mod_auth_user] nvarchar(50) NULL,
    [mod_auth_dt] date NULL,
    [mod_no] int NOT NULL,
    [effective_from] date NOT NULL,
    [effective_to] date NOT NULL,
    [is_current] bit NULL,
    [ssis_step] varchar(50) NOT NULL,
    [source_system] varchar(50) NOT NULL,
    [load_dts] date NOT NULL,
    [update_dts] date NULL,
    [row_hash] binary(32) NOT NULL,
    [update_hash] int NULL,
    [old_id] nvarchar(85) NULL
);
GO
ALTER TABLE [rep].[dim_atm] ADD CONSTRAINT [PK_DimATM] PRIMARY KEY CLUSTERED ([atm_key]);
GO
ALTER TABLE [rep].[dim_atm] ADD CONSTRAINT [DF_DimATM_LoadDTS] DEFAULT (CONVERT([date],getdate())) FOR [load_dts];
GO
--#END [rep].[dim_atm]

--#BEGIN [rep].[dim_customer] | USER_TABLE | modified 2026-11-25 14:58:21 | chars 5776 | sha256 C5A929EC65AE48A2AAE8072E15232A6863E8DD27D9EB5CC90833036D0044D439
CREATE TABLE [rep].[dim_customer]
(
    [customer_key] int IDENTITY(1,1) NOT NULL,
    [customer_id] nvarchar(20) NOT NULL,
    [nrp] nvarchar(20) NULL,
    [client_id_type] nvarchar(50) NULL,
    [customer_type] nvarchar(50) NULL,
    [cif_type] nvarchar(50) NULL,
    [customer_category_code] nvarchar(20) NULL,
    [customer_segment_code] nvarchar(20) NULL,
    [customer_open_date] date NULL,
    [nipt_nid] nvarchar(20) NULL,
    [customer_name] nvarchar(255) NULL,
    [gender] nvarchar(50) NULL,
    [date_of_birth] date NULL,
    [month_of_birth] tinyint NULL,
    [year_of_birth] smallint NULL,
    [minor_flag] bit NULL,
    [place_of_birth] nvarchar(255) NULL,
    [birth_country_code] nvarchar(20) NULL,
    [nationality_country_code] nvarchar(20) NULL,
    [resident_country_code] nvarchar(20) NULL,
    [resident_status] nvarchar(50) NULL,
    [person_title] nvarchar(50) NULL,
    [father_name] nvarchar(255) NULL,
    [marital_status] nvarchar(50) NULL,
    [spouse_name] nvarchar(255) NULL,
    [education_level_code] nvarchar(20) NULL,
    [education_level] nvarchar(50) NULL,
    [occupation_type_code] nvarchar(20) NULL,
    [occupation_type] nvarchar(255) NULL,
    [deceased_flag] bit NULL,
    [deceased_date] date NULL,
    [legal_form_code] nvarchar(20) NULL,
    [legal_form] nvarchar(255) NULL,
    [nace_code] nvarchar(20) NULL,
    [nace_desc] nvarchar(500) NULL,
    [business_license_number] nvarchar(100) NULL,
    [turnover] decimal(18,2) NULL,
    [turnover_level] nvarchar(50) NULL,
    [address_line1] nvarchar(500) NULL,
    [address_line2] nvarchar(500) NULL,
    [address_line3] nvarchar(255) NULL,
    [address_line4] nvarchar(255) NULL,
    [country_of_address] nvarchar(20) NULL,
    [address_type] nvarchar(50) NULL,
    [email_address] nvarchar(255) NULL,
    [mob_iso_no] nvarchar(10) NULL,
    [mobile_phone_number] nvarchar(50) NULL,
    [telephone_number] nvarchar(50) NULL,
    [home_phone_number] nvarchar(50) NULL,
    [aml_risk_classification] nvarchar(50) NULL,
    [aml_risk_classification_date] date NULL,
    [aml_risk_classific_reason] nvarchar(max) NULL,
    [aml_risk_score] decimal(9,2) NULL,
    [aml_risk_create_user_id] nvarchar(50) NULL,
    [aml_risk_valid_user_id] nvarchar(50) NULL,
    [kyc_risk_score] decimal(9,2) NULL,
    [kyc_questionnaire_flag] bit NULL,
    [kyc_questionnaire_type] nvarchar(50) NULL,
    [kyc_questionnaire_open_date] date NULL,
    [kyc_questionnaire_completion_date] date NULL,
    [kyc_questionnaire_status] nvarchar(50) NULL,
    [kyc_questionnaire_substatus] nvarchar(50) NULL,
    [kyc_review_date] date NULL,
    [kyc_review_due_date] date NULL,
    [kyc_review_admin_id] nvarchar(50) NULL,
    [green_card] bit NULL,
    [pep_flag] bit NULL,
    [fatca_status] nvarchar(100) NULL,
    [crs_status] nvarchar(100) NULL,
    [state_res_crs_1] nvarchar(50) NULL,
    [state_res_crs_2] nvarchar(50) NULL,
    [state_res_crs_3] nvarchar(50) NULL,
    [exposure_country] nvarchar(20) NULL,
    [active_customer_flag] nvarchar(5) NULL,
    [amla_active_customer_flag] nvarchar(5) NULL,
    [tax_identification_number] nvarchar(50) NULL,
    [tax_identification_number_1] nvarchar(50) NULL,
    [tax_identification_number_2] nvarchar(50) NULL,
    [tax_identification_number_3] nvarchar(50) NULL,
    [territorial_code] nvarchar(60) NULL,
    [identification_doc_type] nvarchar(100) NULL,
    [identification_doc_id] nvarchar(100) NULL,
    [identification_doc_issue_date] date NULL,
    [identification_doc_expiry_date] date NULL,
    [identification_doc_issuing_authority] nvarchar(255) NULL,
    [identification_doc_place_of_issue] nvarchar(255) NULL,
    [passport_number] nvarchar(50) NULL,
    [national_identity_number] nvarchar(50) NULL,
    [branch_creation_code] nvarchar(20) NULL,
    [branch_managing_code] nvarchar(20) NULL,
    [open_crm_id] nvarchar(50) NULL,
    [crm_managing_id] nvarchar(50) NULL,
    [has_product] nvarchar(5) NULL,
    [cif_status] nvarchar(50) NULL,
    [cif_status_since] date NULL,
    [offboarding_date] date NULL,
    [auth_status] nvarchar(50) NULL,
    [record_creation_date] datetime2(0) NULL,
    [user_record_creation] nvarchar(50) NULL,
    [record_write_date] datetime2(0) NULL,
    [user_record_authorization] nvarchar(50) NULL,
    [record_authorization_date] datetime2(0) NULL,
    [user_record_modification] nvarchar(50) NULL,
    [record_modification_date] datetime2(0) NULL,
    [auth_user_record_modification] nvarchar(50) NULL,
    [auth_record_modification_date] datetime2(0) NULL,
    [mod_no] int NULL,
    [is_current] bit NOT NULL,
    [effective_from] date NOT NULL,
    [effective_to] date NULL,
    [record_insert_ts] datetime2(3) NOT NULL,
    [record_update_ts] datetime2(3) NULL,
    [row_hash] binary(32) NOT NULL,
    [update_hash] int NOT NULL,
    [turnover_ccy] nvarchar(20) NULL,
    [income] decimal(18,2) NULL,
    [income_ccy] nvarchar(10) NULL,
    [legal_action] nvarchar(255) NULL,
    [legal_action_code] nvarchar(20) NULL,
    [pep_function_code] nvarchar(50) NULL,
    [pep_function] nvarchar(255) NULL,
    [pep_relationship_code] nvarchar(50) NULL,
    [pep_relationship] nvarchar(255) NULL,
    [charge_group] nvarchar(255) NULL,
    [is_staff] bit NULL,
    [kyc_reviewed_confirmation] bit NULL
);
GO
ALTER TABLE [rep].[dim_customer] ADD CONSTRAINT [PK_dim_customer] PRIMARY KEY CLUSTERED ([customer_key]);
GO
ALTER TABLE [rep].[dim_customer] ADD CONSTRAINT [DF_dim_customer_ins_ts] DEFAULT (sysdatetime()) FOR [record_insert_ts];
GO
ALTER TABLE [rep].[dim_customer] ADD CONSTRAINT [DF_dim_customer_is_current] DEFAULT ((1)) FOR [is_current];
GO
CREATE NONCLUSTERED INDEX [IX_dim_customer_customer_id_is_current] ON [rep].[dim_customer] ([customer_id], [is_current]) INCLUDE ([customer_name]);
GO
--#END [rep].[dim_customer]

--#BEGIN [rep].[dim_merchant] | USER_TABLE | modified 2026-07-29 11:38:47 | chars 1734 | sha256 1D29E4B5169C4ABD31FDA8C33083BD3564D6742CC9F8DF6714CDB9E16ECA89FD
CREATE TABLE [rep].[dim_merchant]
(
    [merchant_key] int IDENTITY(1,1) NOT NULL,
    [merchant_no] nvarchar(36) NOT NULL,
    [vat_no] nvarchar(80) NOT NULL,
    [app_reference] nvarchar(160) NOT NULL,
    [merchant_name] nvarchar(200) NOT NULL,
    [merchant_dba_name] nvarchar(160) NULL,
    [product_code] nvarchar(40) NOT NULL,
    [contact_name] nvarchar(400) NOT NULL,
    [contact_email] nvarchar(160) NULL,
    [contact_mobile] nvarchar(160) NULL,
    [branch_code] nvarchar(12) NOT NULL,
    [status] nvarchar(4) NOT NULL,
    [terminal_count] int NOT NULL,
    [record_status] nvarchar(4) NOT NULL,
    [auth_status] nvarchar(4) NOT NULL,
    [signature_auth1] nvarchar(36) NULL,
    [signature_name1] nvarchar(100) NULL,
    [signature_auth2] nvarchar(36) NULL,
    [signature_name2] nvarchar(100) NULL,
    [creation_user] nvarchar(50) NOT NULL,
    [creation_dt] datetime2(0) NOT NULL,
    [validation_user] nvarchar(50) NOT NULL,
    [validation_dt] datetime2(0) NOT NULL,
    [modified_by] nvarchar(48) NULL,
    [modified_dt] date NULL,
    [mod_auth_user] nvarchar(50) NULL,
    [mod_auth_dt] date NULL,
    [mod_no] int NOT NULL,
    [sales_representative_user] nvarchar(30) NOT NULL,
    [effective_from] date NOT NULL,
    [effective_to] date NOT NULL,
    [is_current] bit NULL,
    [ssis_step] varchar(50) NULL,
    [source_system] varchar(50) NULL,
    [load_dts] date NOT NULL,
    [update_dts] date NULL,
    [row_hash] binary(32) NOT NULL,
    [update_hash] int NULL
);
GO
ALTER TABLE [rep].[dim_merchant] ADD CONSTRAINT [PK_DimMerchant] PRIMARY KEY CLUSTERED ([merchant_key]);
GO
ALTER TABLE [rep].[dim_merchant] ADD CONSTRAINT [DF_DimMERCH_LoadDTS] DEFAULT (CONVERT([date],getdate())) FOR [load_dts];
GO
--#END [rep].[dim_merchant]

--#BEGIN [rep].[dim_pos] | USER_TABLE | modified 2026-11-19 16:32:03 | chars 2849 | sha256 27379A7126786B8A3435963E37538546F91AAB863894F9F72D9DE3F7D633D050
CREATE TABLE [rep].[dim_pos]
(
    [pos_key] int IDENTITY(1,1) NOT NULL,
    [app_reference] nvarchar(160) NOT NULL,
    [terminal_id] nvarchar(40) NOT NULL,
    [subclient_id] nvarchar(40) NOT NULL,
    [site_id] nvarchar(40) NOT NULL,
    [bank_mid] nvarchar(108) NOT NULL,
    [store_name] nvarchar(240) NULL,
    [store_city] nvarchar(160) NULL,
    [terminal_address] nvarchar(300) NULL,
    [terminal_branch_code] nvarchar(40) NULL,
    [mcc_code] nvarchar(16) NULL,
    [mcc_description] nvarchar(1020) NULL,
    [product_code] nvarchar(40) NULL,
    [product_name] nvarchar(55) NULL,
    [template_id] nvarchar(60) NULL,
    [template_name] nvarchar(1020) NULL,
    [integration_status_code] nvarchar(80) NULL,
    [integration_status_name] varchar(500) NULL,
    [terminal_status] nvarchar(4) NULL,
    [terminal_status_name] varchar(100) NULL,
    [iban] nvarchar(160) NULL,
    [account_no] nvarchar(80) NULL,
    [currency] nvarchar(12) NULL,
    [max_refund_count] nvarchar(40) NULL,
    [max_refund_amount] nvarchar(60) NULL,
    [amex_se_no] nvarchar(40) NULL,
    [amex_offus_comm] nvarchar(40) NULL,
    [amex_onus_comm] nvarchar(40) NULL,
    [mc_offus_comm] nvarchar(40) NULL,
    [mc_onus_comm] nvarchar(40) NULL,
    [visa_offus_comm] nvarchar(40) NULL,
    [visa_onus_comm] nvarchar(40) NULL,
    [purchase_enabled] nvarchar(4) NULL,
    [refund_enabled] nvarchar(4) NULL,
    [void_enabled] nvarchar(4) NULL,
    [preauth_enabled] nvarchar(4) NULL,
    [preauth_compl_enabled] nvarchar(4) NULL,
    [mail_order_enabled] nvarchar(4) NULL,
    [terminal_contract_dt] date NULL,
    [terminal_echo_id] nvarchar(140) NULL,
    [creation_user] nvarchar(48) NULL,
    [creation_dt] date NULL,
    [validation_user] nvarchar(48) NULL,
    [validation_dt] date NULL,
    [modified_by] nvarchar(48) NULL,
    [modified_dt] date NULL,
    [mod_auth_user] nvarchar(50) NULL,
    [mod_auth_dt] date NULL,
    [old_mid] nvarchar(60) NULL,
    [old_tid] nvarchar(50) NULL,
    [effective_from] date NULL,
    [effective_to] date NULL,
    [is_current] bit NULL,
    [ssis_step] varchar(50) NULL,
    [source_system] varchar(50) NULL,
    [load_dts] date NULL,
    [update_dts] date NULL,
    [row_hash] binary(32) NULL,
    [update_hash] int NULL,
    [integration_status_code_name] varchar(255) NULL
);
GO
ALTER TABLE [rep].[dim_pos] ADD CONSTRAINT [PK_DimPOS] PRIMARY KEY CLUSTERED ([pos_key]);
GO
ALTER TABLE [rep].[dim_pos] ADD CONSTRAINT [DF_DimPOS_LoadDTS] DEFAULT (CONVERT([date],getdate())) FOR [load_dts];
GO
CREATE NONCLUSTERED INDEX [ix_dim_pos_old_tid] ON [rep].[dim_pos] ([old_tid], [currency], [effective_from]) INCLUDE ([effective_to], [pos_key]) WHERE ([old_tid] IS NOT NULL);
GO
CREATE NONCLUSTERED INDEX [ix_dim_pos_terminal_id] ON [rep].[dim_pos] ([terminal_id], [effective_from]) INCLUDE ([effective_to], [pos_key]);
GO
--#END [rep].[dim_pos]

--#BEGIN [rep].[dim_user] | USER_TABLE | modified 2026-10-28 11:56:59 | chars 2712 | sha256 135FF7B27E3F689517D5F0C4290B2DF1C6ECCC11D29FD7799566A3F0DB725725
CREATE TABLE [rep].[dim_user]
(
    [employee_key] int IDENTITY(1,1) NOT NULL,
    [flex_user_code] varchar(20) NOT NULL,
    [employee_code] varchar(50) NULL,
    [universal_code] varchar(50) NULL,
    [first_name] varchar(50) NULL,
    [last_name] varchar(50) NULL,
    [customer_id] varchar(20) NULL,
    [insurance_code] varchar(20) NULL,
    [site_code] varchar(10) NULL,
    [branch_code] varchar(10) NULL,
    [temp_branch_code] varchar(10) NULL,
    [division_code] varchar(10) NULL,
    [division] varchar(250) NULL,
    [department_region_code] varchar(10) NULL,
    [department_region] varchar(250) NULL,
    [sector_branch_code] varchar(10) NULL,
    [sector_branch] varchar(250) NULL,
    [unit_code] varchar(10) NULL,
    [unit] varchar(250) NULL,
    [role_category_code] varchar(10) NULL,
    [role_category] varchar(250) NULL,
    [role_code] varchar(10) NULL,
    [role] varchar(250) NULL,
    [position_code] varchar(10) NULL,
    [position] varchar(250) NULL,
    [employement_date] date NULL,
    [termination_date] date NULL,
    [status] varchar(20) NULL,
    [creation_user] varchar(20) NULL,
    [creation_dt] date NULL,
    [validation_user] varchar(20) NULL,
    [validation_dt] date NULL,
    [modified_by] varchar(20) NULL,
    [modified_dt] date NULL,
    [mod_auth_user] varchar(20) NULL,
    [mod_auth_dt] date NULL,
    [mod_no] int NULL,
    [effective_from] date NOT NULL,
    [effective_to] date NOT NULL,
    [is_current] bit NOT NULL,
    [load_dts] datetime2(0) NOT NULL,
    [update_dts] datetime2(0) NULL,
    [row_hash] varbinary(32) NULL,
    [update_hash] int NULL,
    [portfolio_type] nvarchar(10) NULL,
    [record_origin] varchar(20) NOT NULL,
    [user_type] char(1) NULL
);
GO
ALTER TABLE [rep].[dim_user] ADD CONSTRAINT [PK_dim_user_new] PRIMARY KEY CLUSTERED ([employee_key]);
GO
ALTER TABLE [rep].[dim_user] ADD CONSTRAINT [DF_dim_user_new_effective_to] DEFAULT ('9999-12-31') FOR [effective_to];
GO
ALTER TABLE [rep].[dim_user] ADD CONSTRAINT [DF_dim_user_new_is_current] DEFAULT ((1)) FOR [is_current];
GO
ALTER TABLE [rep].[dim_user] ADD CONSTRAINT [DF_dim_user_new_load_dts] DEFAULT (sysdatetime()) FOR [load_dts];
GO
ALTER TABLE [rep].[dim_user] ADD CONSTRAINT [DF_dim_user_record_origin] DEFAULT ('LIVE') FOR [record_origin];
GO
CREATE NONCLUSTERED INDEX [IX_dim_user_new_code_period] ON [rep].[dim_user] ([flex_user_code], [effective_from], [effective_to]) INCLUDE ([is_current]);
GO
CREATE NONCLUSTERED INDEX [IX_dim_user_new_employee_code] ON [rep].[dim_user] ([employee_code]) INCLUDE ([flex_user_code], [is_current]);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_dim_user_new_current] ON [rep].[dim_user] ([flex_user_code]) WHERE ([is_current]=(1));
GO
--#END [rep].[dim_user]

--#BEGIN [rep].[fact_daily_trx] | USER_TABLE | modified 2026-11-24 09:51:07 | chars 3119 | sha256 31903742A035F1BFF3F43DDF9DA42B1EC790678384AA495F03B72FF86112B4C9
CREATE TABLE [rep].[fact_daily_trx]
(
    [reporting_dt] date NULL,
    [input_dt] date NULL,
    [book_dt] date NULL,
    [value_dt] date NULL,
    [initial_dts] datetime2(7) NULL,
    [auth_dts] datetime2(7) NULL,
    [trx_type_id] nvarchar(100) NULL,
    [trx_id] nvarchar(100) NULL,
    [trx_id_entry] nvarchar(150) NOT NULL,
    [external_trx_id] nvarchar(100) NULL,
    [orig_trx_id] nvarchar(100) NULL,
    [trx_status] nvarchar(10) NULL,
    [trx_branch_id] nvarchar(10) NULL,
    [trx_amount_all] decimal(22,3) NULL,
    [trx_amount] decimal(22,3) NULL,
    [trx_currency] nvarchar(10) NULL,
    [debit_customer_id] nvarchar(50) NULL,
    [debit_account_id] nvarchar(50) NULL,
    [debit_acc_branch_id] nvarchar(10) NULL,
    [debit_amount] decimal(22,3) NULL,
    [debit_ccy] nvarchar(10) NULL,
    [credit_customer_id] nvarchar(50) NULL,
    [credit_account_id] nvarchar(50) NULL,
    [credit_acc_branch_id] nvarchar(10) NULL,
    [credit_amount] decimal(22,3) NULL,
    [credit_ccy] nvarchar(10) NULL,
    [is_commission] bit NULL,
    [commission_fee_all] decimal(22,3) NULL,
    [commission_fee] decimal(22,3) NULL,
    [commission_ccy] nvarchar(10) NULL,
    [net_amount] decimal(22,3) NULL,
    [net_dir] nvarchar(5) NULL,
    [is_forex] bit NULL,
    [is_preferential_fx_rate] bit NULL,
    [fx_rate] decimal(18,8) NULL,
    [input_user_id] nvarchar(50) NULL,
    [valid_user_id] nvarchar(50) NULL,
    [is_user_initiated] bit NULL,
    [is_user_ho] bit NULL,
    [is_cust_activity] bit NULL,
    [is_same_cust] bit NULL,
    [is_cust_initiated] bit NULL,
    [is_card_trx] bit NULL,
    [debit_customer_key] int NULL,
    [credit_customer_key] int NULL,
    [debit_account_key] int NULL,
    [credit_account_key] int NULL,
    [input_user_key] int NULL,
    [valid_user_key] int NULL,
    [branch_key] int NULL,
    [primary_client] nvarchar(50) NULL,
    [primary_cl_key] int NULL
);
GO
ALTER TABLE [rep].[fact_daily_trx] ADD CONSTRAINT [PK_dbo_fact_daily_trx] PRIMARY KEY CLUSTERED ([trx_id_entry]);
GO
CREATE NONCLUSTERED INDEX [IX_fact_daily_trx_bookdt_status_custinit] ON [rep].[fact_daily_trx] ([trx_status], [is_cust_initiated], [book_dt]) INCLUDE ([trx_id], [trx_type_id], [trx_branch_id], [input_dt], [trx_amount], [trx_currency], [trx_amount_all], [commission_fee], [commission_ccy], [commission_fee_all], [debit_account_id], [debit_customer_id], [debit_amount], [debit_ccy], [credit_account_id], [credit_customer_id], [credit_amount], [credit_ccy], [input_user_id], [valid_user_id], [trx_id_entry], [debit_customer_key], [credit_customer_key]);
GO
CREATE NONCLUSTERED INDEX [IX_fact_daily_trx_credit_customer_id] ON [rep].[fact_daily_trx] ([credit_customer_id]);
GO
CREATE NONCLUSTERED INDEX [IX_fact_daily_trx_debit_customer_id] ON [rep].[fact_daily_trx] ([debit_customer_id]);
GO
CREATE NONCLUSTERED INDEX [IX_fact_daily_trx_input_dt] ON [rep].[fact_daily_trx] ([input_dt]);
GO
CREATE NONCLUSTERED INDEX [IX_fact_daily_trx_reporting_dt] ON [rep].[fact_daily_trx] ([reporting_dt]);
GO
CREATE NONCLUSTERED INDEX [IX_fact_daily_trx_trx_type_id] ON [rep].[fact_daily_trx] ([trx_type_id]);
GO
--#END [rep].[fact_daily_trx]

--#BEGIN [rep].[fact_trx_add] | USER_TABLE | modified 2026-11-24 11:34:12 | chars 340 | sha256 AB31A669D1BEC320F8E6688B35E6B8168A815A572B8FA03A25F53141F3E9134B
CREATE TABLE [rep].[fact_trx_add]
(
    [trx_id_entry] nvarchar(150) NOT NULL,
    [contract_no] nvarchar(100) NULL,
    [sec_ref_no] nvarchar(100) NULL,
    [trx_desc] nvarchar(500) NULL,
    [ssistep] nvarchar(20) NULL
);
GO
ALTER TABLE [rep].[fact_trx_add] ADD CONSTRAINT [PK_dbo_fact_trx_add] PRIMARY KEY CLUSTERED ([trx_id_entry]);
GO
--#END [rep].[fact_trx_add]

--#BEGIN [rep].[fact_trx_branch] | USER_TABLE | modified 2026-11-24 11:39:28 | chars 701 | sha256 388C753979C425225AAB7DDD3C5B04388EE8D70344D5ACD71B171EEB6FA9CCE0
CREATE TABLE [rep].[fact_trx_branch]
(
    [trx_id_entry] nvarchar(150) NOT NULL,
    [terminal_id] nvarchar(30) NULL,
    [cash_ordering_customer_id] nvarchar(50) NULL,
    [reference] nvarchar(200) NULL,
    [institution] nvarchar(200) NULL,
    [origin_of_funds] nvarchar(200) NULL,
    [income_funds] nvarchar(200) NULL,
    [serial_no] nvarchar(50) NULL,
    [invoice_no] nvarchar(50) NULL,
    [nipt_personal_no_nivf] nvarchar(50) NULL,
    [foreign_exch_transactions] nvarchar(100) NULL,
    [rfid_card_user] nvarchar(50) NULL,
    [rfid_card_number] nvarchar(50) NULL
);
GO
ALTER TABLE [rep].[fact_trx_branch] ADD CONSTRAINT [PK_dbo_fact_trx_branch] PRIMARY KEY CLUSTERED ([trx_id_entry]);
GO
--#END [rep].[fact_trx_branch]

--#BEGIN [rep].[fact_trx_card] | USER_TABLE | modified 2026-11-24 11:41:14 | chars 692 | sha256 C6AA0481E53BA1A7BD86C685C45DB54B8B082B9A6C9C0159A9095ABDE35F6515
CREATE TABLE [rep].[fact_trx_card]
(
    [trx_id_entry] nvarchar(150) NOT NULL,
    [card_id] nvarchar(30) NULL,
    [terminal_id] nvarchar(30) NULL,
    [card_country_code] nvarchar(10) NULL,
    [card_brand] nvarchar(50) NULL,
    [acquirer_id] nvarchar(50) NULL,
    [surcharge_commission] decimal(22,3) NULL,
    [dcc_margin] decimal(22,3) NULL,
    [is_us_on_us] bit NULL,
    [is_us_on_others] bit NULL,
    [is_others_on_us] bit NULL,
    [is_cross_bordered] bit NULL,
    [trx_country_code] nvarchar(10) NULL,
    [terminal_key] int NULL,
    [card_key] int NULL
);
GO
ALTER TABLE [rep].[fact_trx_card] ADD CONSTRAINT [PK_dbo_fact_trx_card] PRIMARY KEY CLUSTERED ([trx_id_entry]);
GO
--#END [rep].[fact_trx_card]

--#BEGIN [rep].[fact_trx_io] | USER_TABLE | modified 2026-11-24 11:44:52 | chars 1385 | sha256 AF6A37875CFA44F4BFDFD6A42AD483A67F0780581FA0D67D43B4DA9AF7B2F14A
CREATE TABLE [rep].[fact_trx_io]
(
    [trx_id_entry] nvarchar(150) NOT NULL,
    [counterparty_value_date] date NULL,
    [ordering_bank_id] nvarchar(100) NULL,
    [beneficiary_bank_id] nvarchar(100) NULL,
    [correspondent_bank_id] nvarchar(100) NULL,
    [ordering_customer] nvarchar(200) NULL,
    [ordering_iban] nvarchar(50) NULL,
    [beneficiary_customer] nvarchar(200) NULL,
    [beneficiary_iban] nvarchar(50) NULL,
    [charge_bearer] nvarchar(10) NULL,
    [charge_fee_all] decimal(22,3) NULL,
    [charge_fee] decimal(22,3) NULL,
    [charge_ccy] nvarchar(10) NULL,
    [debtor_address_1] nvarchar(150) NULL,
    [debtor_address_2] nvarchar(150) NULL,
    [debtor_address_3] nvarchar(150) NULL,
    [debtor_country] nvarchar(10) NULL,
    [creditor_address_1] nvarchar(150) NULL,
    [creditor_address_2] nvarchar(150) NULL,
    [creditor_address_3] nvarchar(150) NULL,
    [creditor_country] nvarchar(10) NULL,
    [ordering_party_code_boa] nvarchar(50) NULL,
    [beneficiary_code_boa] nvarchar(50) NULL,
    [payments_balance_boa] nvarchar(50) NULL,
    [purpose_of_transfer_boa] nvarchar(50) NULL,
    [transaction_code_boa] nvarchar(50) NULL,
    [is_cross_bordered] bit NULL,
    [trx_country_code] nvarchar(10) NULL,
    [nivf] nvarchar(50) NULL
);
GO
ALTER TABLE [rep].[fact_trx_io] ADD CONSTRAINT [PK_rep_fact_trx_io] PRIMARY KEY CLUSTERED ([trx_id_entry]);
GO
--#END [rep].[fact_trx_io]

--#BEGIN [rep].[trx_summary_daily] | USER_TABLE | modified 2026-12-22 15:52:30 | chars 2120 | sha256 8678BCC267C6F9A25D7BE8A54FE812C142424C33ED3327883C5AB37856EB51E2
CREATE TABLE [rep].[trx_summary_daily]
(
    [book_dt] date NOT NULL,
    [cust_role] char(1) NOT NULL,
    [customer_key] bigint NULL,
    [customer_id] nvarchar(50) NULL,
    [client_id_type] varchar(255) NULL,
    [cpty_client_id_type] varchar(255) NULL,
    [crm_user_code] nvarchar(50) NULL,
    [crm_user_name] nvarchar(400) NULL,
    [crm_portfolio_type] nvarchar(100) NULL,
    [crm_sector_code] nvarchar(100) NULL,
    [crm_sector] nvarchar(400) NULL,
    [crm_department_code] nvarchar(100) NULL,
    [crm_department] nvarchar(400) NULL,
    [crm_branch_code] nvarchar(50) NULL,
    [trx_type_id] varchar(100) NULL,
    [trx_status] varchar(10) NULL,
    [trx_ccy] varchar(30) NULL,
    [acc_ccy] varchar(30) NULL,
    [is_same_cust] tinyint NULL,
    [is_forex] tinyint NULL,
    [trx_branch_code] nvarchar(50) NULL,
    [trx_region_code] nvarchar(50) NULL,
    [acc_branch_code] nvarchar(50) NULL,
    [input_user_id] nvarchar(50) NULL,
    [input_user_name] nvarchar(400) NULL,
    [input_sector_code] nvarchar(100) NULL,
    [input_sector] nvarchar(400) NULL,
    [input_department_code] nvarchar(100) NULL,
    [input_department] nvarchar(400) NULL,
    [amt_bucket_eur] decimal(19,2) NULL,
    [amt_bucket_all] decimal(19,2) NULL,
    [cpty_country_code] nvarchar(10) NULL,
    [cpty_bank_code] nvarchar(100) NULL,
    [is_cross_border] tinyint NULL,
    [card_brand] nvarchar(50) NULL,
    [card_scope] varchar(12) NULL,
    [atm_terminal_id] nvarchar(50) NULL,
    [rls_cl_key] varchar(50) NULL,
    [rls_crm_code] varchar(50) NULL,
    [trx_cnt] int NOT NULL,
    [order_cnt] int NOT NULL,
    [amount] decimal(19,2) NULL,
    [amount_all] decimal(19,2) NULL,
    [amount_eur] decimal(19,2) NULL,
    [trx_amount_all] decimal(19,2) NULL,
    [trx_amount_eur] decimal(19,2) NULL,
    [max_trx_amount_all] decimal(19,2) NULL,
    [max_trx_amount_eur] decimal(19,2) NULL,
    [commission_all] decimal(19,2) NOT NULL,
    [commission_eur] decimal(19,2) NOT NULL,
    [charge_fee_all] decimal(19,2) NOT NULL
);
GO
CREATE CLUSTERED COLUMNSTORE INDEX [cci_trx_summary_daily] ON [rep].[trx_summary_daily];
GO
--#END [rep].[trx_summary_daily]

--#BEGIN [tst].[routing_monthly] | USER_TABLE | modified 2026-10-30 17:20:54 | chars 2309 | sha256 5827EF26C7A0BFC07374D854B892F5778C3620D9ABD908C6B628F0AB91D990AC
CREATE TABLE [tst].[routing_monthly]
(
    [Customer_ID] nvarchar(50) NULL,
    [cust_key] int NULL,
    [Customer_Name] nvarchar(255) NULL,
    [id_type] nvarchar(255) NULL,
    [subtype_code] nvarchar(255) NULL,
    [CRM_KAM_Name] varchar(101) NULL,
    [crm_kam_code] varchar(20) NULL,
    [OBA_Customer_Type_Code] nvarchar(255) NULL,
    [OBA_Customer_Type] nvarchar(255) NULL,
    [OBA_Customer_SubType] nvarchar(255) NULL,
    [CRM_KAM_Branch_Code] varchar(10) NULL,
    [CRM_KAM_Branch_Name] nvarchar(250) NULL,
    [YEAR] int NULL,
    [trx_subtype] nvarchar(255) NULL,
    [trx_channel] nvarchar(255) NULL,
    [OBA_MainClient_Type] nvarchar(255) NULL,
    [CRM_Portfolio_Type] nvarchar(10) NULL,
    [Volume_January_ALL] decimal(38,2) NOT NULL,
    [Volume_February_ALL] decimal(38,2) NOT NULL,
    [Volume_March_ALL] decimal(38,2) NOT NULL,
    [Volume_April_ALL] decimal(38,2) NOT NULL,
    [Volume_May_ALL] decimal(38,2) NOT NULL,
    [Volume_June_ALL] decimal(38,2) NOT NULL,
    [Volume_July_ALL] decimal(38,2) NOT NULL,
    [Volume_August_ALL] decimal(38,2) NOT NULL,
    [Volume_September_ALL] decimal(38,2) NOT NULL,
    [Volume_October_ALL] decimal(38,2) NOT NULL,
    [Volume_November_ALL] decimal(38,2) NOT NULL,
    [Volume_December_ALL] decimal(38,2) NOT NULL,
    [Volume_Total_ALL] decimal(38,2) NOT NULL,
    [Volume_January_EUR] decimal(38,2) NOT NULL,
    [Volume_February_EUR] decimal(38,2) NOT NULL,
    [Volume_March_EUR] decimal(38,2) NOT NULL,
    [Volume_April_EUR] decimal(38,2) NOT NULL,
    [Volume_May_EUR] decimal(38,2) NOT NULL,
    [Volume_June_EUR] decimal(38,2) NOT NULL,
    [Volume_July_EUR] decimal(38,2) NOT NULL,
    [Volume_August_EUR] decimal(38,2) NOT NULL,
    [Volume_September_EUR] decimal(38,2) NOT NULL,
    [Volume_October_EUR] decimal(38,2) NOT NULL,
    [Volume_November_EUR] decimal(38,2) NOT NULL,
    [Volume_December_EUR] decimal(38,2) NOT NULL,
    [Volume_Total_EUR] decimal(38,2) NOT NULL
);
GO
CREATE CLUSTERED INDEX [CIX_routing_monthly] ON [tst].[routing_monthly] ([YEAR], [Customer_ID]);
GO
CREATE NONCLUSTERED INDEX [IX_routing_monthly_Year_MainClientType] ON [tst].[routing_monthly] ([YEAR], [OBA_MainClient_Type]);
GO
CREATE NONCLUSTERED INDEX [IX_routing_monthly_Year_TrxSubtype] ON [tst].[routing_monthly] ([YEAR], [trx_subtype]);
GO
--#END [tst].[routing_monthly]

--#BEGIN [rep].[fact_trx_add] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-11-24 11:34:12 | chars 178 | sha256 DACF87901D962021B2F163D953BF1549247836496C1DFAB791E1C4BC02344366
ALTER TABLE [rep].[fact_trx_add] WITH NOCHECK ADD CONSTRAINT [FK_fact_trx_add_fact_daily_trx] FOREIGN KEY ([trx_id_entry]) REFERENCES [rep].[fact_daily_trx] ([trx_id_entry]);
GO
--#END [rep].[fact_trx_add] FOREIGN KEYS

--#BEGIN [rep].[fact_trx_branch] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-11-24 11:39:28 | chars 184 | sha256 EE81EB6040A82D72D4452AE3FD3F7D5B8373DB436A4E52DF7D9A5EA11AECFABC
ALTER TABLE [rep].[fact_trx_branch] WITH NOCHECK ADD CONSTRAINT [FK_fact_trx_branch_fact_daily_trx] FOREIGN KEY ([trx_id_entry]) REFERENCES [rep].[fact_daily_trx] ([trx_id_entry]);
GO
--#END [rep].[fact_trx_branch] FOREIGN KEYS

--#BEGIN [rep].[fact_trx_card] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-11-24 11:41:14 | chars 180 | sha256 8CDA69B8B4C5F14A16B53FFBE9E00E64C4B18AA523E82F98AB469842F5131AE2
ALTER TABLE [rep].[fact_trx_card] WITH NOCHECK ADD CONSTRAINT [FK_fact_trx_card_fact_daily_trx] FOREIGN KEY ([trx_id_entry]) REFERENCES [rep].[fact_daily_trx] ([trx_id_entry]);
GO
--#END [rep].[fact_trx_card] FOREIGN KEYS

--#BEGIN [rep].[fact_trx_io] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-11-24 11:44:52 | chars 176 | sha256 1B914ABBBB31FC35EBA5BFC426F746F151DA6200815AFE9CD974A48C5556650C
ALTER TABLE [rep].[fact_trx_io] WITH NOCHECK ADD CONSTRAINT [FK_fact_trx_io_fact_daily_trx] FOREIGN KEY ([trx_id_entry]) REFERENCES [rep].[fact_daily_trx] ([trx_id_entry]);
GO
--#END [rep].[fact_trx_io] FOREIGN KEYS
-- END OF FILE 08_external_tables.sql
--?>