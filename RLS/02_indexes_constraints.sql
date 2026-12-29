<?code --
-- FILE 02_indexes_constraints.sql | database DataHub | objects 37 | extracted 2026-12-29 10:43:40
USE [DataHub];
GO

--#BEGIN [sec].[access_log] | KEYS_CONSTRAINTS_INDEXES | modified 2026-08-29 14:06:39 | chars 494 | sha256 6C2B89961B51B6C675F7B1A3E46F24B5FBA04E0961AAAD4A8C52B1D06D15032B
ALTER TABLE [sec].[access_log] ADD CONSTRAINT [pk_access_log] PRIMARY KEY CLUSTERED ([log_id]);
GO
ALTER TABLE [sec].[access_log] ADD CONSTRAINT [df_al_utc] DEFAULT (sysutcdatetime()) FOR [event_utc];
GO
CREATE NONCLUSTERED INDEX [ix_access_log_time] ON [sec].[access_log] ([event_utc]) INCLUDE ([flex_user_code], [report_code], [access_level]);
GO
CREATE NONCLUSTERED INDEX [ix_access_log_user] ON [sec].[access_log] ([flex_user_code], [event_utc]) INCLUDE ([report_code], [access_level]);
GO
--#END [sec].[access_log]

--#BEGIN [sec].[access_rule] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-07 20:40:51 | chars 879 | sha256 C648852EB0F2D607426526C65820C21A9E69D7361662A9C351DC9C7AE040A497
ALTER TABLE [sec].[access_rule] ADD CONSTRAINT [pk_access_rule] PRIMARY KEY CLUSTERED ([rule_code]);
GO
ALTER TABLE [sec].[access_rule] ADD CONSTRAINT [df_ar_active] DEFAULT ((1)) FOR [is_active];
GO
ALTER TABLE [sec].[access_rule] ADD CONSTRAINT [df_ar_by] DEFAULT (suser_sname()) FOR [created_by];
GO
ALTER TABLE [sec].[access_rule] ADD CONSTRAINT [df_ar_utc] DEFAULT (sysutcdatetime()) FOR [created_utc];
GO
ALTER TABLE [sec].[access_rule] WITH CHECK ADD CONSTRAINT [ck_ar_dates] CHECK ([valid_to] IS NULL OR [valid_from] IS NULL OR [valid_to]>=[valid_from]);
GO
ALTER TABLE [sec].[access_rule] WITH CHECK ADD CONSTRAINT [ck_ar_effect] CHECK ([effect]='SCOPED' OR [effect]='FULL' OR [effect]='DENY');
GO
CREATE NONCLUSTERED INDEX [ix_ar_report] ON [sec].[access_rule] ([report_code], [is_active]) INCLUDE ([audience_code], [effect], [valid_from], [valid_to], [rule_code]);
GO
--#END [sec].[access_rule]

--#BEGIN [sec].[access_rule_clause] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-07 20:40:51 | chars 136 | sha256 A24F57052B2B95216BB3EA8FB6DFDA9470908256385F6718A360880404CAFB4C
ALTER TABLE [sec].[access_rule_clause] ADD CONSTRAINT [pk_access_rule_clause] PRIMARY KEY CLUSTERED ([rule_code], [predicate_type]);
GO
--#END [sec].[access_rule_clause]

--#BEGIN [sec].[actor_scope] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 17:00:20 | chars 708 | sha256 5A98E8AD781E2C4A860BD8AC4D2F16E614F444A5DDBC47A971314CAB27CA377B
ALTER TABLE [sec].[actor_scope] ADD CONSTRAINT [pk_actor_scope] PRIMARY KEY CLUSTERED ([actor_scope_code]);
GO
ALTER TABLE [sec].[actor_scope] ADD CONSTRAINT [df_as_active] DEFAULT ((1)) FOR [is_active];
GO
ALTER TABLE [sec].[actor_scope] WITH NOCHECK ADD CONSTRAINT [ck_as_global] CHECK ([peer_mode]<>'GLOBAL' OR [member_condition_set_code] IS NOT NULL);
GO
ALTER TABLE [sec].[actor_scope] WITH NOCHECK ADD CONSTRAINT [ck_as_mode] CHECK ([peer_mode]='GLOBAL' OR [peer_mode]='PEER' OR [peer_mode]='SELF');
GO
ALTER TABLE [sec].[actor_scope] WITH NOCHECK ADD CONSTRAINT [ck_as_peer] CHECK ([peer_mode]='PEER' AND [peer_attribute_code] IS NOT NULL OR [peer_mode]<>'PEER' AND [peer_attribute_code] IS NULL);
GO
--#END [sec].[actor_scope]

--#BEGIN [sec].[column_role] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:19:00 | chars 106 | sha256 13FC3EDF52A7C75DB52B5483002008AB8FA8B10E012A695438D845904E52AA74
ALTER TABLE [sec].[column_role] ADD CONSTRAINT [pk_column_role] PRIMARY KEY CLUSTERED ([column_role]);
GO
--#END [sec].[column_role]

--#BEGIN [sec].[condition] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:37:56 | chars 303 | sha256 44307182B334EFA0B3E51F547B40EE93BFA20CC9BAE33D99C41A9D0A38CB61E2
ALTER TABLE [sec].[condition] ADD CONSTRAINT [pk_condition] PRIMARY KEY CLUSTERED ([condition_set_code], [attribute_code]);
GO
ALTER TABLE [sec].[condition] WITH NOCHECK ADD CONSTRAINT [ck_cond_op] CHECK ([operator]='IS_NOT_EMPTY' OR [operator]='IS_EMPTY' OR [operator]='NOT_IN' OR [operator]='IN');
GO
--#END [sec].[condition]

--#BEGIN [sec].[condition_set] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:36:57 | chars 354 | sha256 DA3BD952017935DC673BAD44AD63274D1A41D8C1406EF8D7FF944A59578F48A4
ALTER TABLE [sec].[condition_set] ADD CONSTRAINT [pk_condition_set] PRIMARY KEY CLUSTERED ([condition_set_code]);
GO
ALTER TABLE [sec].[condition_set] ADD CONSTRAINT [df_cs_active] DEFAULT ((1)) FOR [is_active];
GO
ALTER TABLE [sec].[condition_set] WITH NOCHECK ADD CONSTRAINT [ck_cs_kind] CHECK ([set_kind]='MEMBER_FILTER' OR [set_kind]='AUDIENCE');
GO
--#END [sec].[condition_set]

--#BEGIN [sec].[condition_set_member] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:19:00 | chars 394 | sha256 A9DF33F5D6F0CA5BC058F0C91C0470AD3E677DC42EFD679ADE7505A5D6104387
ALTER TABLE [sec].[condition_set_member] ADD CONSTRAINT [pk_condition_set_member] PRIMARY KEY CLUSTERED ([flex_user_code], [condition_set_code]);
GO
ALTER TABLE [sec].[condition_set_member] ADD CONSTRAINT [df_csm_utc] DEFAULT (sysutcdatetime()) FOR [refreshed_utc];
GO
CREATE NONCLUSTERED INDEX [ix_csm_set] ON [sec].[condition_set_member] ([condition_set_code]) INCLUDE ([flex_user_code]);
GO
--#END [sec].[condition_set_member]

--#BEGIN [sec].[condition_value] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:19:00 | chars 148 | sha256 5B80E421F9A57602F093863D7CC4449074F255716D31F8CF47576B24661C4997
ALTER TABLE [sec].[condition_value] ADD CONSTRAINT [pk_condition_value] PRIMARY KEY CLUSTERED ([condition_set_code], [attribute_code], [value]);
GO
--#END [sec].[condition_value]

--#BEGIN [sec].[customer_class] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:19:00 | chars 219 | sha256 96E8EA246FC261E34368BA1334950659F0BE475BD412B8EF8A371ADE7A9695A7
ALTER TABLE [sec].[customer_class] ADD CONSTRAINT [pk_customer_class] PRIMARY KEY CLUSTERED ([customer_class_code]);
GO
ALTER TABLE [sec].[customer_class] ADD CONSTRAINT [df_cc_active] DEFAULT ((1)) FOR [is_active];
GO
--#END [sec].[customer_class]

--#BEGIN [sec].[customer_class_member] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-09 17:54:21 | chars 270 | sha256 A95C2B5BFE28C682C1D7EBAEC93D4081F0BBAF22C117EA9091B857C12A890804
ALTER TABLE [sec].[customer_class_member] ADD CONSTRAINT [pk_customer_class_member] PRIMARY KEY CLUSTERED ([customer_class_code], [customer_key]);
GO
CREATE NONCLUSTERED INDEX [ix_ccm_customer] ON [sec].[customer_class_member] ([customer_no], [customer_class_code]);
GO
--#END [sec].[customer_class_member]

--#BEGIN [sec].[customer_class_term] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 17:04:17 | chars 297 | sha256 4C5BB8DD798547F0EBC25DA7066BC3DD311B26D384B833EE7ABD37A88CBA47E3
ALTER TABLE [sec].[customer_class_term] ADD CONSTRAINT [pk_customer_class_term] PRIMARY KEY CLUSTERED ([customer_class_code], [term_group], [source_column], [value]);
GO
ALTER TABLE [sec].[customer_class_term] WITH NOCHECK ADD CONSTRAINT [ck_cct_op] CHECK ([operator]='NE' OR [operator]='EQ');
GO
--#END [sec].[customer_class_term]

--#BEGIN [sec].[customer_portfolio] | KEYS_CONSTRAINTS_INDEXES | modified 2026-08-29 13:57:20 | chars 378 | sha256 F56ABB5E4F1F0A6A7300D35A6D45712DF829AA17CCE35D33170F41F71572299C
ALTER TABLE [sec].[customer_portfolio] ADD CONSTRAINT [pk_customer_portfolio] PRIMARY KEY CLUSTERED ([customer_no], [portfolio_type]);
GO
ALTER TABLE [sec].[customer_portfolio] ADD CONSTRAINT [df_cp_utc] DEFAULT (sysutcdatetime()) FOR [refreshed_utc];
GO
CREATE NONCLUSTERED INDEX [ix_cp_owner] ON [sec].[customer_portfolio] ([owner_flex_user_code]) INCLUDE ([customer_no]);
GO
--#END [sec].[customer_portfolio]

--#BEGIN [sec].[customer_source_column] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:19:00 | chars 130 | sha256 FBBE0F14072EEF6D743AAB46E256C8DABDB80A4DFE94106974C362109F1AA866
ALTER TABLE [sec].[customer_source_column] ADD CONSTRAINT [pk_customer_source_column] PRIMARY KEY CLUSTERED ([source_column]);
GO
--#END [sec].[customer_source_column]

--#BEGIN [sec].[employee] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:19:00 | chars 314 | sha256 B763358848706F11DC66035B564783DDE22001DEA3536230849B3A82586B6BB2
ALTER TABLE [sec].[employee] ADD CONSTRAINT [pk_employee] PRIMARY KEY CLUSTERED ([flex_user_code]);
GO
ALTER TABLE [sec].[employee] ADD CONSTRAINT [df_employee_refreshed] DEFAULT (sysutcdatetime()) FOR [refreshed_utc];
GO
CREATE UNIQUE NONCLUSTERED INDEX [uq_employee_login] ON [sec].[employee] ([login_name]);
GO
--#END [sec].[employee]

--#BEGIN [sec].[login_alias] | KEYS_CONSTRAINTS_INDEXES | modified 2026-08-29 10:39:40 | chars 421 | sha256 D294AA8BA617DCB3298670DA8C9D742B1F44F243E88C3A62015C49E439AFB59E
ALTER TABLE [sec].[login_alias] ADD CONSTRAINT [pk_login_alias] PRIMARY KEY CLUSTERED ([login_name]);
GO
ALTER TABLE [sec].[login_alias] ADD CONSTRAINT [df_alias_active] DEFAULT ((1)) FOR [is_active];
GO
ALTER TABLE [sec].[login_alias] ADD CONSTRAINT [df_alias_by] DEFAULT (suser_sname()) FOR [created_by];
GO
ALTER TABLE [sec].[login_alias] ADD CONSTRAINT [df_alias_utc] DEFAULT (sysutcdatetime()) FOR [created_utc];
GO
--#END [sec].[login_alias]

--#BEGIN [sec].[predicate_type] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-07 20:40:51 | chars 273 | sha256 7D2D7C3A06551A43522AEDE41563A738DC075BB3898EDA4235AB753502F1548E
ALTER TABLE [sec].[predicate_type] ADD CONSTRAINT [pk_predicate_type] PRIMARY KEY CLUSTERED ([predicate_type]);
GO
ALTER TABLE [sec].[predicate_type] WITH NOCHECK ADD CONSTRAINT [ck_pt_resolves] CHECK ([resolves_from]='ACTOR_SCOPE' OR [resolves_from]='CUSTOMER_CLASS');
GO
--#END [sec].[predicate_type]

--#BEGIN [sec].[refresh_log] | KEYS_CONSTRAINTS_INDEXES | modified 2026-08-29 10:43:28 | chars 105 | sha256 B9E072BFC06F4216143B6F1C760D2259F39E6BFBFED8B36BB137631E9741949B
ALTER TABLE [sec].[refresh_log] ADD CONSTRAINT [pk_refresh_log] PRIMARY KEY CLUSTERED ([refresh_id]);
GO
--#END [sec].[refresh_log]

--#BEGIN [sec].[report] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:19:00 | chars 298 | sha256 7EB2AA6C7E1F26591E563CAE42C7733FC0A33008C7ADAD4F2C93FB729CF6F785
ALTER TABLE [sec].[report] ADD CONSTRAINT [pk_report] PRIMARY KEY CLUSTERED ([report_code]);
GO
ALTER TABLE [sec].[report] ADD CONSTRAINT [df_report_active] DEFAULT ((1)) FOR [is_active];
GO
ALTER TABLE [sec].[report] ADD CONSTRAINT [df_report_utc] DEFAULT (sysutcdatetime()) FOR [created_utc];
GO
--#END [sec].[report]

--#BEGIN [sec].[report_column] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 17:05:44 | chars 439 | sha256 ABA6960CE7A9FD67AB71861017B9C95B323274AB85DCC214CB34B07EDB5E6BDB
ALTER TABLE [sec].[report_column] ADD CONSTRAINT [pk_report_column] PRIMARY KEY CLUSTERED ([report_code], [column_role], [data_column]);
GO
ALTER TABLE [sec].[report_column] ADD CONSTRAINT [df_rc_active] DEFAULT ((1)) FOR [is_active];
GO
ALTER TABLE [sec].[report_column] ADD CONSTRAINT [df_rc_cast] DEFAULT ('VARCHAR(50)') FOR [cast_as];
GO
ALTER TABLE [sec].[report_column] ADD CONSTRAINT [df_rc_ordinal] DEFAULT ((1)) FOR [ordinal];
GO
--#END [sec].[report_column]

--#BEGIN [sec].[trusted_caller] | KEYS_CONSTRAINTS_INDEXES | modified 2026-08-29 13:45:06 | chars 210 | sha256 CE20303B703F67BFCDE1F28BBDD46F9B9A80480F7CDD21793E9BE85BF21710D9
ALTER TABLE [sec].[trusted_caller] ADD CONSTRAINT [pk_trusted_caller] PRIMARY KEY CLUSTERED ([login_name]);
GO
ALTER TABLE [sec].[trusted_caller] ADD CONSTRAINT [df_tc_active] DEFAULT ((1)) FOR [is_active];
GO
--#END [sec].[trusted_caller]

--#BEGIN [sec].[user_access] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-06 17:04:55 | chars 124 | sha256 0B16C4537EAF7848663947EA75A7C1B7A75D17A84E4B684B55C864F331CC3335
ALTER TABLE [sec].[user_access] ADD CONSTRAINT [pk_user_access] PRIMARY KEY CLUSTERED ([flex_user_code], [report_code]);
GO
--#END [sec].[user_access]

--#BEGIN [sec].[user_attribute] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:19:00 | chars 404 | sha256 4E1188A1C5F85AF11CF5629DF5E4D63085744EE742B89AE0D49FB48D67B9EC2D
ALTER TABLE [sec].[user_attribute] ADD CONSTRAINT [pk_user_attribute] PRIMARY KEY CLUSTERED ([flex_user_code], [attribute_code]);
GO
ALTER TABLE [sec].[user_attribute] WITH CHECK ADD CONSTRAINT [ck_ua_nonempty] CHECK (len(ltrim(rtrim([attribute_value])))>(0));
GO
CREATE NONCLUSTERED INDEX [ix_ua_attr_value] ON [sec].[user_attribute] ([attribute_code], [attribute_value]) INCLUDE ([flex_user_code]);
GO
--#END [sec].[user_attribute]

--#BEGIN [sec].[user_attribute_def] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-05 16:19:00 | chars 351 | sha256 730A646A04C3D6B5051643205356720B5E7EA6E44240500237492D8288D3FF68
ALTER TABLE [sec].[user_attribute_def] ADD CONSTRAINT [pk_user_attribute_def] PRIMARY KEY CLUSTERED ([attribute_code]);
GO
ALTER TABLE [sec].[user_attribute_def] ADD CONSTRAINT [uq_user_attribute_def_col] UNIQUE NONCLUSTERED ([source_column]);
GO
ALTER TABLE [sec].[user_attribute_def] ADD CONSTRAINT [df_uad_active] DEFAULT ((1)) FOR [is_active];
GO
--#END [sec].[user_attribute_def]

--#BEGIN [sec].[user_rule_matrix] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-06 17:05:00 | chars 147 | sha256 C3D494DD6D4F0FC52629CF642FCB41ED48A3436C37698D70C2985345AE50906C
ALTER TABLE [sec].[user_rule_matrix] ADD CONSTRAINT [pk_user_rule_matrix] PRIMARY KEY CLUSTERED ([flex_user_code], [report_code], [rule_code]);
GO
--#END [sec].[user_rule_matrix]

--#BEGIN [sec].[user_scope_value] | KEYS_CONSTRAINTS_INDEXES | modified 2026-09-06 17:05:04 | chars 186 | sha256 7D372469894B800B6DAB7F9B1EB348AA122D0E91D04F8EEC866A690003F1F44A
ALTER TABLE [sec].[user_scope_value] ADD CONSTRAINT [pk_user_scope_value] PRIMARY KEY CLUSTERED ([flex_user_code], [report_code], [predicate_type], [predicate_code], [member_value]);
GO
--#END [sec].[user_scope_value]

--#BEGIN [sec].[access_rule] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-07 20:40:51 | chars 312 | sha256 59F76B5441D729B6B393FED527D11D5D9C6545E972C37F705118A1F114614603
ALTER TABLE [sec].[access_rule] WITH CHECK ADD CONSTRAINT [fk_ar_audience] FOREIGN KEY ([audience_code]) REFERENCES [sec].[condition_set] ([condition_set_code]);
GO
ALTER TABLE [sec].[access_rule] WITH CHECK ADD CONSTRAINT [fk_ar_report] FOREIGN KEY ([report_code]) REFERENCES [sec].[report] ([report_code]);
GO
--#END [sec].[access_rule] FOREIGN KEYS

--#BEGIN [sec].[access_rule_clause] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-07 20:40:51 | chars 339 | sha256 F39EC4A254895687C7E09044EBEFCC0159F53499017B2592CE80471820DFDEB0
ALTER TABLE [sec].[access_rule_clause] WITH CHECK ADD CONSTRAINT [fk_arc_rule] FOREIGN KEY ([rule_code]) REFERENCES [sec].[access_rule] ([rule_code]) ON DELETE CASCADE;
GO
ALTER TABLE [sec].[access_rule_clause] WITH CHECK ADD CONSTRAINT [fk_arc_type] FOREIGN KEY ([predicate_type]) REFERENCES [sec].[predicate_type] ([predicate_type]);
GO
--#END [sec].[access_rule_clause] FOREIGN KEYS

--#BEGIN [sec].[actor_scope] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-05 17:00:20 | chars 345 | sha256 727D57895F59D805A113611ABEA93C09FC6102540BDD0C6D7C4C41D6420EE9C1
ALTER TABLE [sec].[actor_scope] WITH NOCHECK ADD CONSTRAINT [fk_as_attr] FOREIGN KEY ([peer_attribute_code]) REFERENCES [sec].[user_attribute_def] ([attribute_code]);
GO
ALTER TABLE [sec].[actor_scope] WITH NOCHECK ADD CONSTRAINT [fk_as_mset] FOREIGN KEY ([member_condition_set_code]) REFERENCES [sec].[condition_set] ([condition_set_code]);
GO
--#END [sec].[actor_scope] FOREIGN KEYS

--#BEGIN [sec].[condition] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-05 16:37:56 | chars 332 | sha256 0AD1273C6E0B612459A18FDB47E12EA3EFA261C21970FB631843D8CFFBDF8916
ALTER TABLE [sec].[condition] WITH NOCHECK ADD CONSTRAINT [fk_cond_attr] FOREIGN KEY ([attribute_code]) REFERENCES [sec].[user_attribute_def] ([attribute_code]);
GO
ALTER TABLE [sec].[condition] WITH NOCHECK ADD CONSTRAINT [fk_cond_set] FOREIGN KEY ([condition_set_code]) REFERENCES [sec].[condition_set] ([condition_set_code]);
GO
--#END [sec].[condition] FOREIGN KEYS

--#BEGIN [sec].[condition_set_member] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-05 16:19:00 | chars 175 | sha256 64A06E12CDFDFBF0E342DDBA0525B3063606103BBF33F10444250E20A3C501F9
ALTER TABLE [sec].[condition_set_member] WITH CHECK ADD CONSTRAINT [fk_csm_set] FOREIGN KEY ([condition_set_code]) REFERENCES [sec].[condition_set] ([condition_set_code]);
GO
--#END [sec].[condition_set_member] FOREIGN KEYS

--#BEGIN [sec].[condition_value] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-05 16:19:00 | chars 225 | sha256 37AFD02E3C2BBBA20C8C09E9F039E177AB30C6789D2B4B0EE5075DE1E178C623
ALTER TABLE [sec].[condition_value] WITH CHECK ADD CONSTRAINT [fk_cv_condition] FOREIGN KEY ([condition_set_code], [attribute_code]) REFERENCES [sec].[condition] ([condition_set_code], [attribute_code]) ON DELETE CASCADE;
GO
--#END [sec].[condition_value] FOREIGN KEYS

--#BEGIN [sec].[customer_class_member] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-09 17:54:21 | chars 181 | sha256 FDE33E7F89D5D7FA6D50D592B5F6F2EF995CBB722DE46A29B7DB74BAA7DB9736
ALTER TABLE [sec].[customer_class_member] WITH CHECK ADD CONSTRAINT [fk_ccm_class] FOREIGN KEY ([customer_class_code]) REFERENCES [sec].[customer_class] ([customer_class_code]);
GO
--#END [sec].[customer_class_member] FOREIGN KEYS

--#BEGIN [sec].[customer_class_term] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-05 17:04:17 | chars 359 | sha256 FCD3006D2CBE32483067F3E5D1FB6DC213C0D688F7E83A222CE2A9E3D22C1ABD
ALTER TABLE [sec].[customer_class_term] WITH NOCHECK ADD CONSTRAINT [fk_cct_class] FOREIGN KEY ([customer_class_code]) REFERENCES [sec].[customer_class] ([customer_class_code]);
GO
ALTER TABLE [sec].[customer_class_term] WITH NOCHECK ADD CONSTRAINT [fk_cct_column] FOREIGN KEY ([source_column]) REFERENCES [sec].[customer_source_column] ([source_column]);
GO
--#END [sec].[customer_class_term] FOREIGN KEYS

--#BEGIN [sec].[predicate_type] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-07 20:40:51 | chars 162 | sha256 5B7984C4DDE5A556E661866D2B14CCFA3AC3BC26F2FA80BBD33F8A1AAD252D09
ALTER TABLE [sec].[predicate_type] WITH NOCHECK ADD CONSTRAINT [fk_pt_column_role] FOREIGN KEY ([column_role]) REFERENCES [sec].[column_role] ([column_role]);
GO
--#END [sec].[predicate_type] FOREIGN KEYS

--#BEGIN [sec].[report_column] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-05 17:05:44 | chars 305 | sha256 28E133AABC021EBF7A7DF42A005209CFF51059C33E2EF004D9B04E0CB193FFD9
ALTER TABLE [sec].[report_column] WITH NOCHECK ADD CONSTRAINT [fk_rc_report] FOREIGN KEY ([report_code]) REFERENCES [sec].[report] ([report_code]);
GO
ALTER TABLE [sec].[report_column] WITH NOCHECK ADD CONSTRAINT [fk_rc_role] FOREIGN KEY ([column_role]) REFERENCES [sec].[column_role] ([column_role]);
GO
--#END [sec].[report_column] FOREIGN KEYS

--#BEGIN [sec].[user_attribute] FOREIGN KEYS | FOREIGN_KEYS | modified 2026-09-05 16:19:00 | chars 331 | sha256 9E06954CB0D07658F8E58063CC1E8E6D3EAD4807C272AEAAB59918E35BE604B2
ALTER TABLE [sec].[user_attribute] WITH CHECK ADD CONSTRAINT [fk_ua_attribute] FOREIGN KEY ([attribute_code]) REFERENCES [sec].[user_attribute_def] ([attribute_code]);
GO
ALTER TABLE [sec].[user_attribute] WITH CHECK ADD CONSTRAINT [fk_ua_employee] FOREIGN KEY ([flex_user_code]) REFERENCES [sec].[employee] ([flex_user_code]);
GO
--#END [sec].[user_attribute] FOREIGN KEYS
-- END OF FILE 02_indexes_constraints.sql
--?>