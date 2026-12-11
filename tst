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
