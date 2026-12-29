<?code --
-- FILE 01_tables.sql | database DataHub | objects 26 | extracted 2026-12-29 10:43:40
USE [DataHub];
GO

--#BEGIN [sec].[access_log] | USER_TABLE | modified 2026-08-29 14:06:39 | chars 500 | sha256 6964D194167901759FF0043548DD5BE8835C630ED41434BFD7B49CF7205F38CE
CREATE TABLE [sec].[access_log]
(
    [log_id] bigint IDENTITY(1,1) NOT NULL,
    [event_utc] datetime2(3) NOT NULL,
    [original_login] nvarchar(128) NOT NULL,
    [effective_login] varchar(128) NULL,
    [flex_user_code] varchar(50) NULL,
    [report_code] varchar(60) NULL,
    [access_level] varchar(20) NOT NULL,
    [decision_reason] nvarchar(400) NULL,
    [rule_count] int NULL,
    [session_id] smallint NOT NULL,
    [host_name] nvarchar(128) NULL,
    [app_name] nvarchar(128) NULL
);
GO
--#END [sec].[access_log]

--#BEGIN [sec].[access_rule] | USER_TABLE | modified 2026-09-07 20:40:51 | chars 396 | sha256 1739EA717A657571BC9139AF852A008556837CC2D78F7E207C702256C8931FFA
CREATE TABLE [sec].[access_rule]
(
    [rule_code] varchar(80) NOT NULL,
    [report_code] varchar(60) NOT NULL,
    [audience_code] varchar(60) NOT NULL,
    [effect] varchar(10) NOT NULL,
    [note] nvarchar(400) NOT NULL,
    [valid_from] date NULL,
    [valid_to] date NULL,
    [is_active] bit NOT NULL,
    [created_by] nvarchar(128) NOT NULL,
    [created_utc] datetime2(3) NOT NULL
);
GO
--#END [sec].[access_rule]

--#BEGIN [sec].[access_rule_clause] | USER_TABLE | modified 2026-09-07 20:40:51 | chars 171 | sha256 8FE1832739A656AF9FBA0127B02C5D5A6F517788790EBBAEB32BA856ECF13B60
CREATE TABLE [sec].[access_rule_clause]
(
    [rule_code] varchar(80) NOT NULL,
    [predicate_type] varchar(30) NOT NULL,
    [predicate_code] varchar(60) NOT NULL
);
GO
--#END [sec].[access_rule_clause]

--#BEGIN [sec].[actor_scope] | USER_TABLE | modified 2026-09-05 17:00:20 | chars 289 | sha256 946C67D880B94A6B28004210F7775AE48770A66399A7C8367100E790C239DCF1
CREATE TABLE [sec].[actor_scope]
(
    [actor_scope_code] varchar(60) NOT NULL,
    [description] nvarchar(300) NOT NULL,
    [peer_mode] varchar(10) NOT NULL,
    [peer_attribute_code] varchar(30) NULL,
    [member_condition_set_code] varchar(60) NULL,
    [is_active] bit NOT NULL
);
GO
--#END [sec].[actor_scope]

--#BEGIN [sec].[column_role] | USER_TABLE | modified 2026-09-05 16:19:00 | chars 122 | sha256 FE0A3C83B82C9B0A95E2D2780C2E5E1F479E328C73961A4709852DEA0A657515
CREATE TABLE [sec].[column_role]
(
    [column_role] varchar(30) NOT NULL,
    [description] nvarchar(200) NOT NULL
);
GO
--#END [sec].[column_role]

--#BEGIN [sec].[condition] | USER_TABLE | modified 2026-09-05 16:37:56 | chars 165 | sha256 840ED423A7335A1FB71E72B9F4A88039D0AAC306BC6B7A73EC0DA75DDB142BF1
CREATE TABLE [sec].[condition]
(
    [condition_set_code] varchar(60) NOT NULL,
    [attribute_code] varchar(30) NOT NULL,
    [operator] varchar(15) NOT NULL
);
GO
--#END [sec].[condition]

--#BEGIN [sec].[condition_set] | USER_TABLE | modified 2026-09-05 16:36:57 | chars 198 | sha256 DC9BC478479BADA27D87BFCC1007B329DA357651F4A0E6BB6ED28FC73AA0960A
CREATE TABLE [sec].[condition_set]
(
    [condition_set_code] varchar(60) NOT NULL,
    [set_kind] varchar(20) NOT NULL,
    [description] nvarchar(300) NOT NULL,
    [is_active] bit NOT NULL
);
GO
--#END [sec].[condition_set]

--#BEGIN [sec].[condition_set_member] | USER_TABLE | modified 2026-09-05 16:19:00 | chars 182 | sha256 89F7042CA7E89965A13B5C7622DB0FC8D5712EA4822F3415A2348686756187F4
CREATE TABLE [sec].[condition_set_member]
(
    [condition_set_code] varchar(60) NOT NULL,
    [flex_user_code] varchar(50) NOT NULL,
    [refreshed_utc] datetime2(3) NOT NULL
);
GO
--#END [sec].[condition_set_member]

--#BEGIN [sec].[condition_value] | USER_TABLE | modified 2026-09-05 16:19:00 | chars 168 | sha256 52AEB76216CFE68E30DF51A3E2EC521407CB090B46861FA57D910EC47E66DC1E
CREATE TABLE [sec].[condition_value]
(
    [condition_set_code] varchar(60) NOT NULL,
    [attribute_code] varchar(30) NOT NULL,
    [value] varchar(50) NOT NULL
);
GO
--#END [sec].[condition_value]

--#BEGIN [sec].[customer_class] | USER_TABLE | modified 2026-09-05 16:19:00 | chars 163 | sha256 CA11B4BEE9587444E53AB90B0E7F29AAA6204CBD281DC45C296C7FBA48D7FAFF
CREATE TABLE [sec].[customer_class]
(
    [customer_class_code] varchar(60) NOT NULL,
    [description] nvarchar(300) NOT NULL,
    [is_active] bit NOT NULL
);
GO
--#END [sec].[customer_class]

--#BEGIN [sec].[customer_class_member] | USER_TABLE | modified 2026-09-09 17:54:21 | chars 171 | sha256 13A157AF87C3F8B984DCBDDB3B87923A16776EF37582815E905184E5AC17F1BF
CREATE TABLE [sec].[customer_class_member]
(
    [customer_class_code] varchar(60) NOT NULL,
    [customer_no] varchar(50) NOT NULL,
    [customer_key] int NOT NULL
);
GO
--#END [sec].[customer_class_member]

--#BEGIN [sec].[customer_class_term] | USER_TABLE | modified 2026-09-05 17:04:17 | chars 247 | sha256 FFDD5DBB055BE5CDFCB496548519A54BAA24A0BF910245AFE46FB057F5F234B8
CREATE TABLE [sec].[customer_class_term]
(
    [customer_class_code] varchar(60) NOT NULL,
    [term_group] smallint NOT NULL,
    [source_column] varchar(128) NOT NULL,
    [operator] varchar(10) NOT NULL,
    [value] varchar(100) NOT NULL
);
GO
--#END [sec].[customer_class_term]

--#BEGIN [sec].[customer_portfolio] | USER_TABLE | modified 2026-08-29 13:57:20 | chars 222 | sha256 2C9DC7F22D097CE224124C6F2ACFF7B5A25F5D3692A596D5366766C4B4FC4EF3
CREATE TABLE [sec].[customer_portfolio]
(
    [customer_no] varchar(50) NOT NULL,
    [portfolio_type] varchar(20) NOT NULL,
    [owner_flex_user_code] varchar(50) NOT NULL,
    [refreshed_utc] datetime2(3) NOT NULL
);
GO
--#END [sec].[customer_portfolio]

--#BEGIN [sec].[customer_source_column] | USER_TABLE | modified 2026-09-05 16:19:00 | chars 136 | sha256 314539AC6297CFB25AC93D418E243078461BFFCBF7FDEF473C20A3DFCF995809
CREATE TABLE [sec].[customer_source_column]
(
    [source_column] varchar(128) NOT NULL,
    [description] nvarchar(200) NOT NULL
);
GO
--#END [sec].[customer_source_column]

--#BEGIN [sec].[employee] | USER_TABLE | modified 2026-09-05 16:19:00 | chars 163 | sha256 D91BF32795CB32F06ACD8B9C6109B6C5A4D08BEE55989EA8DF84DEF9BB5E1976
CREATE TABLE [sec].[employee]
(
    [flex_user_code] varchar(50) NOT NULL,
    [login_name] varchar(128) NOT NULL,
    [refreshed_utc] datetime2(3) NOT NULL
);
GO
--#END [sec].[employee]

--#BEGIN [sec].[login_alias] | USER_TABLE | modified 2026-08-29 10:39:40 | chars 270 | sha256 44C398ACC8E1202C9BDB7A110619D207A4258FF497E240F0EF689A3101300938
CREATE TABLE [sec].[login_alias]
(
    [login_name] varchar(128) NOT NULL,
    [flex_user_code] varchar(50) NOT NULL,
    [note] nvarchar(400) NOT NULL,
    [created_by] nvarchar(128) NOT NULL,
    [created_utc] datetime2(3) NOT NULL,
    [is_active] bit NOT NULL
);
GO
--#END [sec].[login_alias]

--#BEGIN [sec].[predicate_type] | USER_TABLE | modified 2026-09-07 20:40:51 | chars 210 | sha256 9C4782DE496D7878FAABF25CC62180FCE805066574EDC1664ED1B13B83E7DA69
CREATE TABLE [sec].[predicate_type]
(
    [predicate_type] varchar(30) NOT NULL,
    [column_role] varchar(30) NOT NULL,
    [resolves_from] varchar(30) NOT NULL,
    [description] nvarchar(300) NOT NULL
);
GO
--#END [sec].[predicate_type]

--#BEGIN [sec].[refresh_log] | USER_TABLE | modified 2026-08-29 10:43:28 | chars 298 | sha256 0FCE1F125DB941322C7EAD18095F35E4B0089C6DC83DEB0E0900259C55DA74E5
CREATE TABLE [sec].[refresh_log]
(
    [refresh_id] int IDENTITY(1,1) NOT NULL,
    [component] varchar(60) NOT NULL,
    [started_utc] datetime2(3) NOT NULL,
    [finished_utc] datetime2(3) NULL,
    [row_count] int NULL,
    [status] varchar(20) NOT NULL,
    [message] nvarchar(2000) NULL
);
GO
--#END [sec].[refresh_log]

--#BEGIN [sec].[report] | USER_TABLE | modified 2026-09-05 16:19:00 | chars 350 | sha256 A83FC17674126AB41FC9579B2024ABF5B4A5D98DC3CEC4149F3F960A3C9D013B
CREATE TABLE [sec].[report]
(
    [report_code] varchar(60) NOT NULL,
    [display_name] nvarchar(200) NOT NULL,
    [report_group] varchar(60) NULL,
    [base_object] nvarchar(300) NOT NULL,
    [secured_object] nvarchar(300) NOT NULL,
    [is_active] bit NOT NULL,
    [owner_name] nvarchar(128) NULL,
    [created_utc] datetime2(3) NOT NULL
);
GO
--#END [sec].[report]

--#BEGIN [sec].[report_column] | USER_TABLE | modified 2026-09-05 17:05:44 | chars 253 | sha256 3D2181D2E9A25A3910348063925A788B7C3C5B9B55211986D3063A31F21E4A45
CREATE TABLE [sec].[report_column]
(
    [report_code] varchar(60) NOT NULL,
    [column_role] varchar(30) NOT NULL,
    [data_column] sysname NOT NULL,
    [ordinal] smallint NOT NULL,
    [cast_as] varchar(30) NULL,
    [is_active] bit NOT NULL
);
GO
--#END [sec].[report_column]

--#BEGIN [sec].[trusted_caller] | USER_TABLE | modified 2026-08-29 13:45:06 | chars 194 | sha256 D326957819AB0A5E282FAE9545A11F1CC912ABF4D20D9575F9BB7421E52CF107
CREATE TABLE [sec].[trusted_caller]
(
    [login_name] nvarchar(128) NOT NULL,
    [purpose] nvarchar(300) NOT NULL,
    [approved_by] nvarchar(128) NOT NULL,
    [is_active] bit NOT NULL
);
GO
--#END [sec].[trusted_caller]

--#BEGIN [sec].[user_access] | USER_TABLE | modified 2026-09-06 17:04:55 | chars 208 | sha256 8CA917808D9326FDC525A108764A6A16840EFCDEB51E7943BB175ED72E844D0D
CREATE TABLE [sec].[user_access]
(
    [flex_user_code] varchar(50) NOT NULL,
    [report_code] varchar(60) NOT NULL,
    [access_level] varchar(20) NOT NULL,
    [decision_reason] varchar(40) NOT NULL
);
GO
--#END [sec].[user_access]

--#BEGIN [sec].[user_attribute] | USER_TABLE | modified 2026-09-05 16:19:00 | chars 173 | sha256 1F672C23C41EFB037338AAF207A5FDF268318CEE6174B43A31E2121D754535DD
CREATE TABLE [sec].[user_attribute]
(
    [flex_user_code] varchar(50) NOT NULL,
    [attribute_code] varchar(30) NOT NULL,
    [attribute_value] varchar(50) NOT NULL
);
GO
--#END [sec].[user_attribute]

--#BEGIN [sec].[user_attribute_def] | USER_TABLE | modified 2026-09-05 16:19:00 | chars 200 | sha256 8933CC05A5AEC80095D4AE28F73D9463D0844381DF51F793D67472FEC50D706D
CREATE TABLE [sec].[user_attribute_def]
(
    [attribute_code] varchar(30) NOT NULL,
    [source_column] sysname NOT NULL,
    [description] nvarchar(200) NOT NULL,
    [is_active] bit NOT NULL
);
GO
--#END [sec].[user_attribute_def]

--#BEGIN [sec].[user_rule_matrix] | USER_TABLE | modified 2026-09-06 17:05:00 | chars 392 | sha256 7DBF14282E9C1A4104B6F4F9A9E62DCCB63CC3EFD8B21EFDC90F33FB89F85346
CREATE TABLE [sec].[user_rule_matrix]
(
    [flex_user_code] varchar(50) NOT NULL,
    [report_code] varchar(60) NOT NULL,
    [rule_code] varchar(80) NOT NULL,
    [customer_class_code] varchar(60) NULL,
    [customer_portfolio_scope] varchar(60) NULL,
    [portfolio_scope_code] varchar(60) NULL,
    [input_user_scope_code] varchar(60) NULL,
    [branch_scope_code] varchar(60) NULL
);
GO
--#END [sec].[user_rule_matrix]

--#BEGIN [sec].[user_scope_value] | USER_TABLE | modified 2026-09-06 17:05:04 | chars 255 | sha256 A8B5D6052D6495F0BF75E4894340F3E23EC92FCAD1BC16B7878FBF7C207A3D50
CREATE TABLE [sec].[user_scope_value]
(
    [flex_user_code] varchar(50) NOT NULL,
    [report_code] varchar(60) NOT NULL,
    [predicate_type] varchar(30) NOT NULL,
    [predicate_code] varchar(60) NOT NULL,
    [member_value] varchar(50) NOT NULL
);
GO
--#END [sec].[user_scope_value]
-- END OF FILE 01_tables.sql
--?>