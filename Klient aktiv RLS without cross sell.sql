--Active_Inactive Customers - Non Retail

--Non_Retail_Active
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
            THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME),120)
        ELSE CONVERT(date,DT_HAPJE,103)
    END AS Dt_Hapje,
    Tipi_Klientit,
    OBA_CLIENT_TYPE_L2,
    OBA_CLIENT_TYPE_L3,
    CEL,
    Profesioni,
    Gjinia,
    CONVERT(date,DATELINDJA,103) AS Datelindja,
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
    CAST(SUM(a.CA+a.SA+a.TD+a.LOANS+a.USED_OVD+a.UNUSED_OVD+a.CARDS_USED_CREDIT+NR_LC_LG+nr_debit_cards) AS DECIMAL(5,0)) AS Total_Open_Products,
    CIF_Status,
    K1,
    K2,
    K3,
    K4,
    rpt_date,
    AKTIVITETI
FROM
(
    select case when b.CBS_CUSTOMER_CATEGORY = '3' then 'Staff'
			when b.CBS_CUSTOMER_CATEGORY = '5' then 'PB'
			else a.NRP 
		End as NRP, 

isnull(NRP_DELTA,'') as  NRP_DELTA, DEGA_CODE,Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME,
 case when b.CBS_CUSTOMER_CATEGORY = '3' then 'Staff'
			when b.CBS_CUSTOMER_CATEGORY = '5' then 'PB'
			else EMRI
		End as EMRI,

DT_HAPJE,'Pro vsb' as Tipi_Klientit, 
CEL, PROFESIONI, GJINIA, DATELINDJA, MOSHA, Vendelindja, CA,  SA, TD,  LOANS ,  USED_OVD,  UNUSED_OVD,   CARDS_USED_CREDIT,  NR_LC_LG, isnull(nr_debit_cards,0) as nr_debit_cards,balanca_eur,AVG_AMOUNT_EUR,
isnull(K1_VSB_PRO,0) as K1, isnull(K2_VSB_PRO,0) as K2,isnull(K3_VSB_PRO,0) as K3 , isnull(K4_VSB_PRO,0) as K4  ,
CIF_STATUS, a.rpt_date ,Max_Trn_Date,LAST_TRN_DT,a.OBA_CLIENT_TYPE_L2 , a.OBA_CLIENT_TYPE_L3 , a.OTP_CLIENT_BUSINESS_SEGMENT,a.AKTIVITETI
from [rpt].[vw_daily_active_clients_Secured] a
left join  [ref].[DimMappClient] b on b.ID COLLATE SQL_Latin1_General_CP1_CI_AS =a.ClientTypeId
where  [F_KLIENTI_AKTIV_PRO_VSB] =1 and [F_KLIENTI_NON_RETAIL_PRO_VSB]=1   
and a.rpt_date= @rpt_date
) a
GROUP BY
    NRP,NRP_DELTA,DEGA_CODE,Branch_Name,CRM_CODE,DEGA_CRM,CRM_NAME,
    EMRI,DT_HAPJE,Tipi_Klientit,OBA_CLIENT_TYPE_L2,OBA_CLIENT_TYPE_L3,
    CEL,PROFESIONI,GJINIA,DATELINDJA,MOSHA,Vendelindja,
    CA,SA,TD,LOANS,USED_OVD,UNUSED_OVD,CARDS_USED_CREDIT,
    NR_LC_LG,balanca_eur,AVG_AMOUNT_EUR,
    K1,K2,K3,K4,CIF_STATUS,rpt_date,
    Max_Trn_Date,LAST_TRN_DT,nr_debit_cards,
    OTP_CLIENT_BUSINESS_SEGMENT,AKTIVITETI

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
            THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME),120)
        ELSE CONVERT(date,DT_HAPJE,103)
    END AS Dt_Hapje,
    Tipi_Klientit,
    OBA_CLIENT_TYPE_L2,
    OBA_CLIENT_TYPE_L3,
    CEL,
    Profesioni,
    Gjinia,
    CONVERT(date,DATELINDJA,103) AS Datelindja,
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
    CAST(SUM(a.CA+a.SA+a.TD+a.LOANS+a.USED_OVD+a.UNUSED_OVD+a.CARDS_USED_CREDIT+NR_LC_LG+nr_debit_cards) AS DECIMAL(5,0)) AS Total_Open_Products,
    CIF_Status,
    K1,
    K2,
    K3,
    K4,
    rpt_date,
    AKTIVITETI
FROM
(
   select  case when b.CBS_CUSTOMER_CATEGORY = '3' then 'Staff'
			when b.CBS_CUSTOMER_CATEGORY = '5' then 'PB'
			else a.NRP 

		End as NRP ,  isnull(NRP_DELTA ,'') as  NRP_DELTA,
		DEGA_CODE ,
		Branch_Name ,
		CRM_CODE , 
		DEGA_CRM , 
		CRM_NAME , 
		case when b.CBS_CUSTOMER_CATEGORY = '3' then 'Staff'
			when b.CBS_CUSTOMER_CATEGORY = '5' then 'PB'
			else EMRI 
		End as 	EMRI, 
		DT_HAPJE,
		'Business' as Tipi_Klientit, 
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
		isnull(nr_debit_cards,0) as nr_debit_cards,
		balanca_eur,
		AVG_AMOUNT_EUR, 
		AKTIVITETI,
		CIF_STATUS,
	a.rpt_date,
	Max_Trn_Date,
	LAST_TRN_DT,
	a.OBA_CLIENT_TYPE_L2 COLLATE SQL_Latin1_General_CP1_CI_AS OBA_CLIENT_TYPE_L2,
	a.OBA_CLIENT_TYPE_L3 COLLATE SQL_Latin1_General_CP1_CI_AS OBA_CLIENT_TYPE_L3,
	a.OTP_CLIENT_BUSINESS_SEGMENT COLLATE SQL_Latin1_General_CP1_CI_AS  OTP_CLIENT_BUSINESS_SEGMENT,
	isnull(a.K1_BUSINESS,0) as K1, isnull(K2_BUSINESS,0) as K2,isnull(K3_BUSINESS,0) as K3 , isnull(K4_BUSINESS,0) as K4  
from  [rpt].[vw_daily_active_clients_Secured] a
left join  [ref].[DimMappClient] b on b.ID COLLATE SQL_Latin1_General_CP1_CI_AS =a.ClientTypeId
where   [F_KLIENTI_AKTIV_BUSINESS] =1 and [F_KLIENTI_BUSINESS] =1    
and a.rpt_date=@rpt_date
) a
GROUP BY
    NRP,NRP_DELTA,DEGA_CODE,Branch_Name,CRM_CODE,DEGA_CRM,CRM_NAME,
    EMRI,DT_HAPJE,Tipi_Klientit,OBA_CLIENT_TYPE_L2,OBA_CLIENT_TYPE_L3,
    CEL,PROFESIONI,GJINIA,DATELINDJA,MOSHA,Vendelindja,
    CA,SA,TD,LOANS,USED_OVD,UNUSED_OVD,CARDS_USED_CREDIT,
    NR_LC_LG,balanca_eur,AVG_AMOUNT_EUR,
    CIF_STATUS,rpt_date,
    Max_Trn_Date,LAST_TRN_DT,
    K1,K2,K3,K4,
    nr_debit_cards,
    OTP_CLIENT_BUSINESS_SEGMENT,
    AKTIVITETI;
	
	
	
--Non_Retail_Inactive
WITH previous_month AS
(
    SELECT MAX(DateId) AS previous_rpt_date
    FROM  [ref].[Date]
    WHERE IsEoMWorkDay = 1
      AND DateId < GETDATE()
      AND MONTH(DateId) = MONTH(GETDATE()) - 2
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
            THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME),120)
        ELSE CONVERT(date,DT_HAPJE,103)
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
    CAST(SUM(a.CA+a.SA+a.TD+a.LOANS+a.USED_OVD+a.UNUSED_OVD+a.CARDS_USED_CREDIT+NR_LC_LG+nr_debit_cards) AS DECIMAL(5,0)) AS Total_Open_Products,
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
            WHEN b.CBS_CUSTOMER_CATEGORY='3' THEN 'Staff'
            WHEN b.CBS_CUSTOMER_CATEGORY='5' THEN 'PB'
            ELSE inac.NRP
        END AS NRP,

        ISNULL(NRP_DELTA,'') AS NRP_DELTA,
        inac.DEGA_CODE,
        Branch_Name,
        inac.CRM_CODE,
        inac.DEGA_CRM,
        inac.CRM_NAME,

        CASE
            WHEN b.CBS_CUSTOMER_CATEGORY='3' THEN 'Staff'
            WHEN b.CBS_CUSTOMER_CATEGORY='5' THEN 'PB'
            ELSE inac.EMRI
        END AS EMRI,

        inac.DT_HAPJE,
        'Pro vsb' AS Tipi_Klientit,
        inac.CEL,
        inac.PROFESIONI,
        inac.GJINIA,
        CONVERT(date,inac.DATELINDJA,103) DATELINDJA,
        inac.MOSHA,
        inac.VENDELINDJA AS Vendlindja,
        inac.CA,
        inac.SA,
        inac.TD,
        inac.LOANS,
        inac.USED_OVD,
        ISNULL(nr_debit_cards,0) AS nr_debit_cards,
        inac.UNUSED_OVD,
        inac.CARDS_USED_CREDIT,
        inac.NR_LC_LG,
        inac.CIF_STATUS,
        inac.rpt_date,
        inac.OBA_CLIENT_TYPE_L3,
        inac.OBA_CLIENT_TYPE_L2,
        ISNULL(ac.K1,0) AS K1,
        ISNULL(ac.K2,0) AS K2,
        ISNULL(ac.K3,0) AS K3,
        ISNULL(ac.K4,0) AS K4,
        Max_Trn_Date,
        LAST_TRN_DT,
        inac.balanca_eur,
        AVG_AMOUNT_EUR,
        inac.OTP_CLIENT_BUSINESS_SEGMENT,
        AKTIVITETI
    FROM  [rpt].[vw_daily_active_clients_Secured] inac
    LEFT JOIN  [ref].[DimMappClient] b
        ON b.ID COLLATE SQL_Latin1_General_CP1_CI_AS = inac.ClientTypeId
    LEFT JOIN
    (
        SELECT DISTINCT
            nrp,
            ISNULL(K1_VSB_PRO,0) AS K1,
            ISNULL(K2_VSB_PRO,0) AS K2,
            ISNULL(K3_VSB_PRO,0) AS K3,
            ISNULL(K4_VSB_PRO,0) AS K4
        FROM  [rpt].[vw_daily_active_clients_Secured]
        WHERE F_KLIENTI_AKTIV_PRO_VSB=1
          AND F_KLIENTI_NON_RETAIL_PRO_VSB=1
          AND rpt_date=(SELECT previous_rpt_date FROM previous_month)
    ) ac
        ON inac.nrp=ac.nrp
    WHERE INAC.F_KLIENTI_AKTIV_PRO_VSB=0
      AND INAC.F_KLIENTI_NON_RETAIL_PRO_VSB=1
      AND inac.rpt_date=@rpt_date
) a
GROUP BY
    NRP,NRP_DELTA,DEGA_CODE,Branch_Name,CRM_CODE,DEGA_CRM,CRM_NAME,
    EMRI,DT_HAPJE,Tipi_Klientit,a.OBA_CLIENT_TYPE_L2,a.OBA_CLIENT_TYPE_L3,
    CEL,PROFESIONI,GJINIA,DATELINDJA,MOSHA,Vendlindja,
    CA,SA,TD,LOANS,USED_OVD,UNUSED_OVD,CARDS_USED_CREDIT,
    NR_LC_LG,K1,K2,K3,K4,CIF_STATUS,rpt_date,
    Max_Trn_Date,LAST_TRN_DT,balanca_eur,AVG_AMOUNT_EUR,
    nr_debit_cards,OTP_CLIENT_BUSINESS_SEGMENT,AKTIVITETI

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
            THEN CONVERT(VARCHAR(19),CAST(DT_HAPJE AS DATETIME),120)
        ELSE CONVERT(date,DT_HAPJE,103)
    END AS Dt_Hapje,
    Tipi_Klientit,
    OBA_CLIENT_TYPE_L2,
    OBA_CLIENT_TYPE_L3,
    CEL,
    Profesioni,
    Gjinia,
    CONVERT(date,DATELINDJA,103) AS Datelindja,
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
    CAST(SUM(a.CA+a.SA+a.TD+a.LOANS+a.USED_OVD+a.UNUSED_OVD+a.CARDS_USED_CREDIT+NR_LC_LG+nr_debit_cards) AS DECIMAL(5,0)) AS Total_Open_Products,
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
            WHEN b.CBS_CUSTOMER_CATEGORY='3' THEN 'Staff'
            WHEN b.CBS_CUSTOMER_CATEGORY='5' THEN 'PB'
            ELSE a.NRP
        END AS NRP,

        ISNULL(NRP_DELTA,'') AS NRP_DELTA,
        DEGA_CODE,
        Branch_Name,
        CRM_CODE,
        DEGA_CRM,
        CRM_NAME,

        CASE
            WHEN b.CBS_CUSTOMER_CATEGORY='3' THEN 'Staff'
            WHEN b.CBS_CUSTOMER_CATEGORY='5' THEN 'PB'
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
        ISNULL(nr_debit_cards,0) AS nr_debit_cards,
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
        ISNULL(a.K1_BUSINESS,0) AS K1,
        ISNULL(a.K2_BUSINESS,0) AS K2,
        ISNULL(a.K3_BUSINESS,0) AS K3,
        ISNULL(a.K4_BUSINESS,0) AS K4
    FROM [rpt].[vw_daily_active_clients_Secured] a
    LEFT JOIN  [ref].[DimMappClient] b
        ON b.ID COLLATE SQL_Latin1_General_CP1_CI_AS=a.ClientTypeId
    WHERE F_KLIENTI_AKTIV_BUSINESS=0
      AND F_KLIENTI_BUSINESS=1
      AND a.rpt_date=@rpt_date
) a
GROUP BY
    NRP,NRP_DELTA,DEGA_CODE,Branch_Name,CRM_CODE,DEGA_CRM,CRM_NAME,
    EMRI,DT_HAPJE,Tipi_Klientit,OBA_CLIENT_TYPE_L2,OBA_CLIENT_TYPE_L3,
    CEL,PROFESIONI,GJINIA,DATELINDJA,MOSHA,Vendelindja,
    CA,SA,TD,LOANS,USED_OVD,UNUSED_OVD,CARDS_USED_CREDIT,
    NR_LC_LG,balanca_eur,AVG_AMOUNT_EUR,
    Max_Trn_Date,LAST_TRN_DT,nr_debit_cards,
    OTP_CLIENT_BUSINESS_SEGMENT,
    K1,K2,K3,K4,
    CIF_STATUS,rpt_date,AKTIVITETI;
	
--Parameter
select rpt_date
from [rpt].[vw_daily_active_clients_Secured]
group by rpt_date
order by rpt_date desc


--Active_InActive Customers - Retail 
--Retail_Active
select NRP, NRP_DELTA ,EMRI, Dega_Code, Branch_Name, CRM_Code, Dega_CRM, CRM_Name,  
case when DT_HAPJE like '%M' THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME), 120) ELSE convert(date, dt_hapje,103) END  Dt_Hapje

,Tipi_Klientit, OBA_CLIENT_TYPE_L2,
OBA_CLIENT_TYPE_L3, CEL, Profesioni, Gjinia, convert(date,DATELINDJA,103) Datelindja,Mosha, Vendelindja as Vendlindja, CA,SA,TD,LOANS,USED_OVD, isnull(dif,0) as dif,
UNUSED_OVD,CARDS_USED_CREDIT,NR_LC_LG,balanca_eur,AVG_AMOUNT_EUR, Max_Trn_Date,LAST_TRN_DT,nr_debit_cards ,OTP_CLIENT_BUSINESS_SEGMENT,
cast(sum(a.CA+A.SA+A.TD+A.LOANS+A.USED_OVD+A.UNUSED_OVD+A.CARDS_USED_CREDIT+NR_LC_LG+nr_debit_cards) as decimal(5,0)) as Total_Open_Products, K1, K2, K3,CIF_Status,rpt_date 
from
(
select   case when b.CBS_CUSTOMER_CATEGORY = '3' then 'Staff'
			when b.CBS_CUSTOMER_CATEGORY = '5' then 'PB'
			else a.NRP 
		End as NRP ,
		isnull(NRP_DELTA,'') as  NRP_DELTA, DEGA_CODE,Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME,
	case when b.CBS_CUSTOMER_CATEGORY = '3' then 'Staff'
			when b.CBS_CUSTOMER_CATEGORY = '5' then 'PB'
			else EMRI
	End as EMRI,
		
		DT_HAPJE,'Retail' as Tipi_Klientit, CEL, PROFESIONI, GJINIA, DATELINDJA, MOSHA, Vendelindja, CA,  SA, 
  TD,  LOANS ,  USED_OVD,  UNUSED_OVD,   CARDS_USED_CREDIT,  NR_LC_LG, isnull(nr_debit_cards,0) as nr_debit_cards,
 balanca_eur,AVG_AMOUNT_EUR, isnull(K1_INDIVID,0) as K1, isnull(K2_INDIVID,0) as K2, isnull(K3_INDIVID,0) AS K3,CIF_STATUS, a.rpt_date ,Max_Trn_Date,LAST_TRN_DT,a.OTP_CLIENT_BUSINESS_SEGMENT,a.OBA_CLIENT_TYPE_L2 ,a.OBA_CLIENT_TYPE_L3,
  DATEDIFF(MONTH, Max_Trn_Date,cast(a.rpt_date as date)) AS  dif
from  [rpt].[vw_daily_active_clients_Secured] a
left join  [ref].[DimMappClient] b on b.ID COLLATE SQL_Latin1_General_CP1_CI_AS =a.ClientTypeId
where  [F_RETAIL_CLIENT]=1 and F_KLIENTI_AKTIV_INDIVID = 1   
and a.rpt_date=@rpt_date
) a
group by NRP, NRP_DELTA,DEGA_CODE,Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME, EMRI, DT_HAPJE,Tipi_Klientit, OBA_CLIENT_TYPE_L2 ,OBA_CLIENT_TYPE_L3 , CEL, PROFESIONI, GJINIA,   DATELINDJA, MOSHA, 
Vendelindja, CA,SA,TD,LOANS ,USED_OVD, UNUSED_OVD,CARDS_USED_CREDIT,NR_LC_LG,balanca_eur,AVG_AMOUNT_EUR, K1, K2, K3,CIF_STATUS,rpt_date ,Max_Trn_Date,LAST_TRN_DT,nr_debit_cards,OTP_CLIENT_BUSINESS_SEGMENT,dif

--Retail_InActive
with previous_month as 
(
select max(DateId) as previous_rpt_date
from   [ref].[date] 
where IsEoMWorkDay=1 and DateId < getdate() and month(DateId)=month(getdate())-2
) 

select NRP, NRP_DELTA , DEGA_CODE,Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME, EMRI, 
case when DT_HAPJE like '%M' THEN CONVERT(VARCHAR(19), CAST(DT_HAPJE AS DATETIME), 120) ELSE convert(date, dt_hapje,103) END DT_HAPJE
,Tipi_Klientit,a.OBA_CLIENT_TYPE_L2,
a.OBA_CLIENT_TYPE_L3,  CEL,  PROFESIONI, GJINIA, DATELINDJA, MOSHA, Vendlindja, CA,SA,TD,LOANS,USED_OVD, isnull(dif,0) as dif,
UNUSED_OVD,CARDS_USED_CREDIT,NR_LC_LG,Max_Trn_Date,LAST_TRN_DT,balanca_eur,AVG_AMOUNT_EUR, nr_debit_cards ,OTP_CLIENT_BUSINESS_SEGMENT,
cast(sum(a.CA+A.SA+A.TD+A.LOANS+A.USED_OVD+A.UNUSED_OVD+A.CARDS_USED_CREDIT+NR_LC_LG+nr_debit_cards) as decimal(5,0)) as Total_OpenProducts ,K1,K2,K3, CIF_Status,rpt_date 
from(
select  
 case when b.CBS_CUSTOMER_CATEGORY = '3' then 'Staff'
			when b.CBS_CUSTOMER_CATEGORY = '5' then 'PB'
			else inac.NRP
		End as NRP,
		
isnull(NRP_DELTA,'') as  NRP_DELTA , inac.DEGA_CODE,  Branch_Name,inac.CRM_CODE, inac.DEGA_CRM, inac.CRM_NAME,
case when b.CBS_CUSTOMER_CATEGORY = '3' then 'Staff'
			when b.CBS_CUSTOMER_CATEGORY = '5' then 'PB'
			else inac.EMRI
			End as EMRI,

inac.DT_HAPJE,'Retail' as Tipi_Klientit, inac.CEL, inac.PROFESIONI, inac.GJINIA, 
convert(date,inac.DATELINDJA,103) DATELINDJA, inac.MOSHA, inac.VENDELINDJA as Vendlindja, inac.CA, inac.SA, inac.TD, inac.LOANS ,inac.USED_OVD,isnull(nr_debit_cards,0) as nr_debit_cards
,inac.UNUSED_OVD, INAC.CARDS_USED_CREDIT, inac.NR_LC_LG, inac.CIF_STATUS, inac.rpt_date, inac.OBA_CLIENT_TYPE_L3 , inac.OBA_CLIENT_TYPE_L2 ,
isnull(ac.K1_INDIVID,0) as K1, isnull(ac.K2_INDIVID,0) as K2, isnull(ac.K3_INDIVID,0) AS K3,Max_Trn_Date,LAST_TRN_DT,inac.balanca_eur,AVG_AMOUNT_EUR, inac.OTP_CLIENT_BUSINESS_SEGMENT,   DATEDIFF(MONTH, Max_Trn_Date,cast(inac.rpt_date as date)) AS  dif
from  [rpt].[vw_daily_active_clients_Secured] inac
left join  [ref].[DimMappClient] b on b.ID COLLATE SQL_Latin1_General_CP1_CI_AS =inac.ClientTypeId
left join (
		select distinct nrp,  K1_INDIVID, K2_INDIVID, K3_INDIVID from  [rpt].[vw_daily_active_clients_Secured] where F_KLIENTI_AKTIV_INDIVID = 1 and  [F_RETAIL_CLIENT]=1 
		and rpt_date= (select previous_rpt_date from previous_month) /*previous month*/
		) ac on inac.nrp=ac.nrp
where inac.F_KLIENTI_AKTIV_INDIVID = 0 and  inac.F_RETAIL_CLIENT=1 and inac.rpt_date=@rpt_date /*current month*/ 
)a

group by NRP, NRP_DELTA,DEGA_CODE,Branch_Name, CRM_CODE, DEGA_CRM, CRM_NAME, EMRI, DT_HAPJE,Tipi_Klientit, a.OBA_CLIENT_TYPE_L2 , a.OBA_CLIENT_TYPE_L3 ,CEL, PROFESIONI, GJINIA,   DATELINDJA, MOSHA, Vendlindja, CA,SA,TD,LOANS
,USED_OVD, UNUSED_OVD,CARDS_USED_CREDIT,NR_LC_LG ,K1,K2,K3,CIF_STATUS,rpt_date ,Max_Trn_Date,LAST_TRN_DT,balanca_eur,AVG_AMOUNT_EUR,nr_debit_cards,OTP_CLIENT_BUSINESS_SEGMENT,dif

--Parameter
select rpt_date
from [rpt].[vw_daily_active_clients_Secured]
group by rpt_date
order by rpt_date desc


--Junior Premium Dashboard 
--Junior_region
WITH RefDates AS (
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
    FROM  [ref].[date]
),

FilteredClients AS (
    SELECT 
        a.nrp,
        a.rpt_date,
        br.RegionId,
        br.Region,
        a.dega_code,         
        br.branchID           
    FROM  [rpt].[vw_daily_active_clients_Secured] a
    LEFT JOIN  [ref].[BranchesClosed] clos  
        ON clos.closed_branch_code = a.dega_code COLLATE SQL_Latin1_General_CP1_CI_AS 
    LEFT JOIN  [ref].[DimBranches] br  
        ON br.BranchId = COALESCE(
            clos.transferred_branch_code, 
            a.dega_code COLLATE SQL_Latin1_General_CP1_CI_AS
        )
    WHERE a.F_RETAIL_CLIENT = 1 
      AND a.F_KLIENTI_AKTIV_INDIVID = 1
      AND a.mosha BETWEEN 0 AND 29
),

Agg AS (
    SELECT 
        fc.RegionId,

        SUM(CASE WHEN fc.rpt_date = rd.EOY_date THEN 1 ELSE 0 END) AS eoy_stock,
        SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 ELSE 0 END) AS previous_stock,
        SUM(CASE WHEN fc.rpt_date = rd.curr_date THEN 1 ELSE 0 END) AS current_stock

    FROM FilteredClients fc
    CROSS JOIN RefDates rd
    GROUP BY fc.RegionId
)

SELECT 
    CAST(YEAR(rd.EOY_date) AS NVARCHAR) AS year,
    br.Region,

    ISNULL(a.eoy_stock, 0) AS eoy_stock,  
    ISNULL(a.previous_stock, 0) AS previous_stock,
    ISNULL(a.current_stock, 0) AS current_stock,

    ISNULL(a.current_stock, 0) - ISNULL(a.previous_stock, 0) AS growth_prv,
    ISNULL(a.current_stock, 0) - ISNULL(a.eoy_stock, 0) AS growth_eoy

FROM RefDates rd
CROSS JOIN (
    SELECT DISTINCT RegionId, Region 
    FROM  [ref].[DimBranches]
) br
LEFT JOIN Agg a 
    ON br.RegionId = a.RegionId
	
--Premium_region
WITH RefDates AS (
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
    FROM  [ref].[date]
),

FilteredClients AS (
    SELECT 
        a.nrp,
        a.rpt_date,
        br.RegionId,
        br.Region,
        a.dega_code,     
        br.branchID      
    FROM  [rpt].[vw_daily_active_clients_Secured] a
    LEFT JOIN  [ref].[BranchesClosed] clos  
        ON clos.closed_branch_code = a.dega_code COLLATE SQL_Latin1_General_CP1_CI_AS 
    LEFT JOIN  [ref].[DimBranches] br  
        ON br.BranchId = COALESCE(
            clos.transferred_branch_code, 
            a.dega_code COLLATE SQL_Latin1_General_CP1_CI_AS
        )
    WHERE a.F_RETAIL_CLIENT = 1 
      AND a.F_KLIENTI_AKTIV_INDIVID = 1
      AND a.OTP_CLIENT_BUSINESS_SEGMENT_CODE = '9'
),

Agg AS (
    SELECT 
        fc.RegionId,

        SUM(CASE WHEN fc.rpt_date = rd.EOY_date THEN 1 ELSE 0 END) AS eoy_stock,
        SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 ELSE 0 END) AS previous_stock,
        SUM(CASE WHEN fc.rpt_date = rd.curr_date THEN 1 ELSE 0 END) AS current_stock

    FROM FilteredClients fc
    CROSS JOIN RefDates rd
    GROUP BY fc.RegionId
)

SELECT 
    CAST(YEAR(rd.EOY_date) AS NVARCHAR) AS year,
    br.Region,

    ISNULL(a.eoy_stock, 0) AS eoy_stock,  
    ISNULL(a.previous_stock, 0) AS previous_stock,
    ISNULL(a.current_stock, 0) AS current_stock,

    ISNULL(a.current_stock, 0) - ISNULL(a.previous_stock, 0) AS growth_prv,
    ISNULL(a.current_stock, 0) - ISNULL(a.eoy_stock, 0) AS growth_eoy

FROM RefDates rd
CROSS JOIN (
    SELECT DISTINCT RegionId, Region 
    FROM  [ref].[DimBranches]
) br
LEFT JOIN Agg a 
    ON br.RegionId = a.RegionId
	order by Region desc;
	
--Junior_branch
-- junior Branch Dataset
WITH RefDates AS (
    SELECT 
        (SELECT MAX(DateID) 
         FROM  [ref].[date] 
         WHERE IsWorkDay = 1 
           AND MonthId = 12 
           AND YearId = YEAR(DATEADD(YEAR, -1, @date))
        ) AS EOY_date,   -- Data e fundit e vitit të kaluar
        (SELECT MAX(DateId) 
         FROM  [ref].[date] 
         WHERE IsWorkDay = 1 
           AND IsEoMWorkDay = 1 
           AND DateId < @date
        ) AS prev_EOM_Date, -- Fundi i muajit paraardhës
        CAST(@date AS DATE) AS curr_date   -- Muaji raportues
),
FilteredClients AS (
    SELECT 
        a.nrp,
        a.rpt_date,
        br.BranchId,
        COALESCE(clos.closed_branch, a.branch_name COLLATE SQL_Latin1_General_CP1_CI_AS) AS branch_name
    FROM  [rpt].[vw_daily_active_clients_Secured] a
    LEFT JOIN  [ref].[BranchesClosed] clos  
        ON clos.closed_branch_code = a.dega_code COLLATE SQL_Latin1_General_CP1_CI_AS 
    LEFT JOIN  [ref].[DimBranches] br  
        ON br.BranchId = COALESCE(clos.transferred_branch_code, a.dega_code COLLATE SQL_Latin1_General_CP1_CI_AS) 
    WHERE a.F_RETAIL_CLIENT = 1 
      AND a.F_KLIENTI_AKTIV_INDIVID = 1 
      AND a.mosha BETWEEN 0 AND 29
)
SELECT 
    CAST(YEAR(rd.EOY_date) AS NVARCHAR) AS year,
    COALESCE(fc.branch_name, br.Branch) AS branch,
    ISNULL(SUM(CASE WHEN fc.rpt_date = rd.EOY_date THEN 1 END),0) AS eoy_stock,
    ISNULL(SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 END),0) AS previous_stock,
    ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date THEN 1 END),0) AS current_stock,
    ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date THEN 1 END),0)  
      - ISNULL(SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 END),0) AS growth_prv,
    ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date THEN 1 END),0) 
      - ISNULL(SUM(CASE WHEN fc.rpt_date = rd.EOY_date THEN 1 END),0) AS growth_eoy
FROM RefDates rd
CROSS JOIN (SELECT DISTINCT BranchId, Branch FROM  [ref].[DimBranches]) br
LEFT JOIN FilteredClients fc  
    ON fc.BranchId COLLATE SQL_Latin1_General_CP1_CI_AS = br.BranchId
GROUP BY COALESCE(fc.branch_name, br.Branch), rd.EOY_date;

--Premium_branch
-- premium Branch Dataset
WITH RefDates AS (
    SELECT 
        (SELECT MAX(DateID) 
         FROM  [ref].[date] 
         WHERE IsWorkDay = 1 
           AND MonthId = 12 
           AND YearId = YEAR(DATEADD(YEAR, -1, @date))
        ) AS EOY_date,   -- Data e fundit e vitit të kaluar
        (SELECT MAX(DateId) 
         FROM  [ref].[date] 
         WHERE IsWorkDay = 1 
           AND IsEoMWorkDay = 1 
           AND DateId < @date
        ) AS prev_EOM_Date, -- Fundi i muajit paraardhës
        CAST(@date AS DATE) AS curr_date   -- Muaji raportues
),
FilteredClients AS (
    SELECT 
        a.nrp,
        a.rpt_date,
        br.BranchId,
        COALESCE(clos.closed_branch, a.branch_name COLLATE SQL_Latin1_General_CP1_CI_AS) AS branch_name
    FROM  [rpt].[vw_daily_active_clients_Secured] a
    LEFT JOIN  [ref].[BranchesClosed] clos  
        ON clos.closed_branch_code = a.dega_code COLLATE SQL_Latin1_General_CP1_CI_AS 
    LEFT JOIN  [ref].[DimBranches] br  
        ON br.BranchId = COALESCE(clos.transferred_branch_code, a.dega_code COLLATE SQL_Latin1_General_CP1_CI_AS) 
    WHERE a.F_RETAIL_CLIENT = 1 
      AND a.F_KLIENTI_AKTIV_INDIVID = 1 
      AND a.OTP_CLIENT_BUSINESS_SEGMENT_CODE='9'
)
SELECT 
    CAST(YEAR(rd.EOY_date) AS NVARCHAR) AS year,
    COALESCE(fc.branch_name, br.Branch) AS branch,
    ISNULL(SUM(CASE WHEN fc.rpt_date = rd.EOY_date THEN 1 END),0) AS eoy_stock,
    ISNULL(SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 END),0) AS previous_stock,
    ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date THEN 1 END),0) AS current_stock,
    ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date THEN 1 END),0)  
      - ISNULL(SUM(CASE WHEN fc.rpt_date = rd.prev_EOM_Date THEN 1 END),0) AS growth_prv,
    ISNULL(SUM(CASE WHEN fc.rpt_date = rd.curr_date THEN 1 END),0) 
      - ISNULL(SUM(CASE WHEN fc.rpt_date = rd.EOY_date THEN 1 END),0) AS growth_eoy
FROM RefDates rd
CROSS JOIN (SELECT DISTINCT BranchId, Branch FROM  [ref].[DimBranches]) br
LEFT JOIN FilteredClients fc  
    ON fc.BranchId COLLATE SQL_Latin1_General_CP1_CI_AS = br.BranchId
GROUP BY COALESCE(fc.branch_name, br.Branch), rd.EOY_date;

---Non Individuals With Product 
--Klienti_Aktiv_Daily
select 
ci.RPT_DATE
,ci.CUSTOMER_NO 
,ci.Full_name_company
,c.TIPI_KLIENTIT
,ci.NIPT as NIPT_NIUS
,c.AKTIVITETI	
,ci.SEKTORI_EKONOMIK_PUNEDHENESIT_NACE
,ci.LEGAL_FORM_OF_COMPANY
,ci.CLASIFIC
,ci.MOBILE_NUMBER
,ci.E_MAIL
,ci.LEGAL_REPRESENTATION
,ci.LEGAL_REPRESENTATION_NAME 
,ci.ADDRESS_OF_COMPANY 
FROM  [rpt].[vw_daily_active_clients_Secured] c
inner join [dbo].[Client_Detailed_Information] ci on ci.CUSTOMER_NO COLLATE SQL_Latin1_General_CP1_CI_AS =c.NRP and c.rpt_date = ci.RPT_DATE
where  c.TIPI_KLIENTIT <> 'i'
and (CIF_STATUS = 'OPEN' or CIF_STATUS = 'O')


--Risk to Inactivate Customers
--DataSet1
select A.*
from
(
select NRP as Customer_ID,
DEGA_CODE,
Emri as Customer_Name,
CRM_NAME,
LAST_TRN_DT,
cast (DT_HAPJE as date) as DT_HAPJE,
case when TIPI_KLIENTIT='i' then 'Individ' 
     when TIPI_KLIENTIT='pv' then 'Pro & VSB'
	 when TIPI_KLIENTIT='c' then 'Corporate' else TIPI_KLIENTIT end as TIPI_KLIENTIT ,
CEL,
MOSHA,
rpt_date,
DATENAME(MONTH, LAST_TRN_DT) AS Months_last_trx ----
from  [rpt].[vw_daily_active_clients_Secured] c
left join  [ref].[Date] d_rpt on d_rpt.DateId = c.rpt_date
LEFT JOIN  [ref].[Date] d_trn ON d_trn.DateId = c.LAST_TRN_DT
where rpt_date=@eomDate
and F_KLIENTI_AKTIV_INDIVID='1' and K3_INDIVID='1' and K1_INDIVID = 0 and K2_INDIVID = 0

--and isnull(MAX_TRN_DATE,'1900-01-01') <=DATEADD(month, -5,@eomDate)
AND ISNULL(d_trn.YYYYMM, 190001) <= 
        (
            YEAR(DATEADD(MONTH, -5, c.rpt_date)) * 100 +
            MONTH(DATEADD(MONTH, -5,c.rpt_date))
        )
)A

--EomDate
SELECT distinct

f.rpt_date AS EOMDate

FROM [dbo].[retail_pro_vsb_clients_his_flex] f

inner join [ref].[Date] d on d.DateId = f.rpt_date

WHERE d.IsEoMWorkDay = 1


ORDER BY f.rpt_date DESC

