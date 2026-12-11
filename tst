exec sec.usp_explain_access @flex_user_code = 'BJ003130', @report_code = 'RPT_CACT'

section	access_level	decision_reason
Decision	SCOPED	SCOPED_BY_RULE

section	attribute_code	attribute_value
Employee attributes	BRANCH	001
Employee attributes	DIVISION	3
Employee attributes	EMPLOYEE	BJ002763
Employee attributes	REGION	2
Employee attributes	ROLE	10
Employee attributes	ROLE_CATEGORY	3
Employee attributes	SECTOR	443

section	condition_set_code	description
Audiences matched	AUD_BUS_PM	Product management sector

section	rule_code	audience_code	effect	note
Rules fired	CACT_BUS_PM	AUD_BUS_PM	SCOPED	
Rules fired	CACT_BUS_PM_KAMPORT	AUD_BUS_PM	SCOPED	Portfolio Manager: scoped to accounts within KAM portfolio.

section	rule_code	customer_class_code	customer_portfolio_scope	portfolio_scope_code	input_user_scope_code	branch_scope_code
Rule matrix	CACT_BUS_PM	CC_BUSINESS	NULL	NULL	NULL	NULL
Rule matrix	CACT_BUS_PM_KAMPORT	NULL	NULL	AS_BKAM_ANY	NULL	NULL

section	predicate_type	predicate_code	value_count	sample_values
Resolved scope values	PORTFOLIO_SCOPE	AS_BKAM_ANY	36	BJ000323,BJ000324,BJ000429,BJ001109,BJ001151,BJ001173,BJ001326,BJ001381,BJ001382,BJ001498,BJ001599,BJ001607,BJ001616,BJ001634,BJ001650,BJ001677,BJ001703,BJ001917,BJ001993,BJ002114

section	customer_class_code	customer_count
Customer classes referenced	CC_BUSINESS	27931


///////////////////////////////////////////////////////////////////////////

select dc.customer_key, dc.customer_id, dc.client_id_type, 
dmc.OBA_MAINCLIENT_TYPE_CODE, dmc.OBA_MAINCLIENT_TYPE,
dmc.OBA_CLIENT_TYPE_CODE, dmc.OBA_CLIENT_TYPE,
dc.crm_managing_id, dc.effective_from, dc.effective_to
from rep.dim_customer dc
join ref.DimMappClient dmc on dmc.id = dc.client_id_type
where customer_id = '036027189'

customer_key	customer_id	client_id_type	OBA_MAINCLIENT_TYPE_CODE	OBA_MAINCLIENT_TYPE	OBA_CLIENT_TYPE_CODE	OBA_CLIENT_TYPE	crm_managing_id	effective_from	effective_to
941158	036027189	C4110202	101	Retail	1002	Pro&Vsb	BJ002114	2026-02-17	2026-11-18
1288504	036027189	C4110202	101	Retail	1002	Pro&Vsb	BJ002114	2026-11-19	2026-11-20
2305364	036027189	C4110202	101	Retail	1002	Pro&Vsb	BJ002114	2026-11-24	9999-12-31

select * from rep.dim_user where flex_user_code = 'BJ002114'

employee_key	flex_user_code	employee_code	universal_code	first_name	last_name	customer_id	insurance_code	site_code	branch_code	temp_branch_code	division_code	division	department_region_code	department_region	sector_branch_code	sector_branch	unit_code	unit	role_category_code	role_category	role_code	role	position_code	position	employement_date	termination_date	status	creation_user	creation_dt	validation_user	validation_dt	modified_by	modified_dt	mod_auth_user	mod_auth_dt	mod_no	effective_from	effective_to	is_current	load_dts	update_dts	row_hash	update_hash	portfolio_type	record_origin	user_type
2673	BJ002114	BJ002114	BJ002114	Uarda	Alltari	033777107	I15914056P	62	441	441	1	Retail banking division	29	Blue region	582	Durres vollga branch	-1	NULL	2	Branch staff	6	Crm business	570	Crm business at durres vollga branch	2022-03-21	NULL	Active	BJ002518	2026-08-31	BJ003012	2026-08-31	BJ002518	2026-09-30	BJ003012	2026-09-30	64	2022-03-21	2026-11-13	0	2026-09-15 16:36:12	2026-11-17 04:30:10	0x39E2041B4AA7EF2D780C66FFC9E3B16344620C5902DA6EA962C474A3A7687468	-1096334724	BCRM	LIVE	B
3898	BJ002114	BJ002114	BJ002114	Uarda	Alltari	033777107	I15914056P	57	001	441	3	Business banking division	12	Mid corporate and leasing department	592	Mid corporate sector, business centers	-1	NULL	3	Ho staff	10	Specialist	1629	Crm mid corporate at mid corporate sector-business centers	2022-03-21	NULL	Active	BJ002518	2026-08-31	BJ003012	2026-08-31	NULL	NULL	NULL	NULL	64	2026-11-16	9999-12-31	1	2026-11-17 04:30:10	NULL	0xFBE914564105684C6E26D46F4F269B412544CBFA260ABCF991FBA4F1EE1FE905	-1136298329	BKAM	LIVE	H
