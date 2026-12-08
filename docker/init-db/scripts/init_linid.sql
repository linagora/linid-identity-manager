-- All users are created by account admin. The admin row uses a deterministic
-- UUID so other rows can reference it directly through created_by / updated_by.
INSERT
INTO accounts (act_id, external_id, email, lastname, firstname, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-00000000a001', 'admin',
        'admin@example.com', 'admin_ln', 'admin_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000a002', 'user1', 'user1@example.com', 'user1_ln', 'user1_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000a003', 'user2', 'user2@example.com', 'user2_ln', 'user2_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000a004', 'user3', 'user3@example.com', 'user3_ln', 'user3_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000a005', 'user4', 'user4@example.com', 'user4_ln', 'user4_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000a006', 'user5', 'user5@example.com', 'user5_ln', 'user5_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000a007', 'user6', 'user6@example.com', 'user6_ln', 'user6_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000a008', 'user7', 'user7@example.com', 'user7_ln', 'user7_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000a009', 'user8', 'user8@example.com', 'user8_ln', 'user8_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000a010', 'user9', 'user9@example.com', 'user9_ln', 'user9_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000a011', 'user10', 'user10@example.com', 'user10_ln', 'user10_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (email) DO NOTHING;

-- Technical account of sync-api, recorded as the author of its writes. Its
-- UUID is the SYNC_TECHNICAL_ACCOUNT_ID of the dev and e2e environments.
INSERT
INTO accounts (act_id, external_id, email, lastname, firstname, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-00000000a012', 'sync-api', 'sync-api@example.com', 'API', 'Sync',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (email) DO NOTHING;

-- Account without any role: no global role and no functional role, as it is
-- attached to no organizational unit. The e2e scenarios call with it the
-- endpoints that every authenticated user can call.
INSERT
INTO accounts (act_id, external_id, email, lastname, firstname, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-00000000a013', 'norole', 'norole@example.com', 'norole_ln', 'norole_fn',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (email) DO NOTHING;

INSERT
INTO account_status (act_id, validity_period, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-00000000a013',
        tstzrange('2024-01-01 00:00:00+00'::timestamptz, NULL, '[)'),
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (act_id) DO NOTHING;

-- Account declared SUPER_ADMIN by LINID_SUPER_ADMIN_SUB in the E2E environment.
INSERT
INTO accounts (act_id, external_id, email, lastname, firstname, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-00000000a014', 'superadmin', 'superadmin@example.com', 'superadmin_ln',
        'superadmin_fn', '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (email) DO NOTHING;

INSERT
INTO account_status (act_id, validity_period, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-00000000a014',
        tstzrange('2024-01-01 00:00:00+00'::timestamptz, NULL, '[)'),
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (act_id) DO NOTHING;

-- Accounts of the row-level security scenarios: one per global role, holding
-- only this role.
INSERT
INTO accounts (act_id, external_id, email, lastname, firstname, created_by, updated_by)
SELECT seed.act_id::UUID, seed.external_id, seed.external_id || '@example.com', seed.external_id, 'RLS',
       '00000000-0000-4000-8000-00000000a001',
       '00000000-0000-4000-8000-00000000a001'
FROM (VALUES ('00000000-0000-4000-8000-00000000c001', 'rls-accounts-admin'),
             ('00000000-0000-4000-8000-00000000c002', 'rls-accounts-auditor'),
             ('00000000-0000-4000-8000-00000000c003', 'rls-ou-admin'),
             ('00000000-0000-4000-8000-00000000c004', 'rls-ou-auditor'),
             ('00000000-0000-4000-8000-00000000c005', 'rls-groups-admin'),
             ('00000000-0000-4000-8000-00000000c006', 'rls-groups-auditor'),
             ('00000000-0000-4000-8000-00000000c007', 'rls-roles-admin'),
             ('00000000-0000-4000-8000-00000000c008', 'rls-roles-auditor'),
             ('00000000-0000-4000-8000-00000000c009', 'rls-applications-admin'),
             ('00000000-0000-4000-8000-00000000c00a', 'rls-applications-auditor'),
             ('00000000-0000-4000-8000-00000000c00b', 'rls-administrators-manager'),
             ('00000000-0000-4000-8000-00000000c00c', 'rls-ou-manager'),
             ('00000000-0000-4000-8000-00000000c00d', 'rls-group-manager'),
             ('00000000-0000-4000-8000-00000000c00e', 'rls-application-manager'))
         AS seed (act_id, external_id)
ON CONFLICT (email) DO NOTHING;

INSERT
INTO account_status (act_id, validity_period, created_by, updated_by)
SELECT a.act_id,
       tstzrange('2024-01-01 00:00:00+00'::timestamptz, NULL, '[)'),
       '00000000-0000-4000-8000-00000000a001',
       '00000000-0000-4000-8000-00000000a001'
FROM accounts a
WHERE a.external_id LIKE 'rls-%'
ON CONFLICT (act_id) DO NOTHING;

INSERT
INTO global_roles (act_id, role, created_by, updated_by)
SELECT seed.act_id::UUID, seed.role,
       '00000000-0000-4000-8000-00000000a001',
       '00000000-0000-4000-8000-00000000a001'
FROM (VALUES ('00000000-0000-4000-8000-00000000c001', 'ACCOUNTS_ADMIN'),
             ('00000000-0000-4000-8000-00000000c002', 'ACCOUNTS_AUDITOR'),
             ('00000000-0000-4000-8000-00000000c003', 'ORGANIZATIONAL_UNITS_ADMIN'),
             ('00000000-0000-4000-8000-00000000c004', 'ORGANIZATIONAL_UNITS_AUDITOR'),
             ('00000000-0000-4000-8000-00000000c005', 'GROUPS_ADMIN'),
             ('00000000-0000-4000-8000-00000000c006', 'GROUPS_AUDITOR'),
             ('00000000-0000-4000-8000-00000000c007', 'ROLES_ADMIN'),
             ('00000000-0000-4000-8000-00000000c008', 'ROLES_AUDITOR'),
             ('00000000-0000-4000-8000-00000000c009', 'APPLICATIONS_ADMIN'),
             ('00000000-0000-4000-8000-00000000c00a', 'APPLICATIONS_AUDITOR'),
             ('00000000-0000-4000-8000-00000000c00b', 'ADMINISTRATORS_MANAGER'))
         AS seed (act_id, role)
ON CONFLICT (act_id, role) DO NOTHING;

-- Default functional role held by the accounts created by the e2e scenarios.
-- The UUID is deterministic so the scenarios can reference it directly.
INSERT
INTO roles (rol_id, code, name, description, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-00000000f001', 'MEMBER', 'Member', 'Default functional role',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (code) DO NOTHING;

-- Lifecycle test accounts. Each row covers one case of the lifecycle UI
-- matrix from issue #112. UUIDs are deterministic so that e2e scenarios can
-- target them directly through /accounts/{id}. account_status rows below are
-- expressed relatively to now() so the cases stay valid regardless of when
-- the test environment is rebuilt.
INSERT
INTO accounts (act_id, external_id, email, lastname, firstname, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-0000000000c1', 'lifecycle-c1',
        'lifecycle-c1@example.com', 'FutureStart', 'Inactive',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000c2', 'lifecycle-c2',
        'lifecycle-c2@example.com', 'NotActivated', 'Inactive',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000c3', 'lifecycle-c3',
        'lifecycle-c3@example.com', 'NoEnd', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000c4', 'lifecycle-c4',
        'lifecycle-c4@example.com', 'EndFar', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000c5', 'lifecycle-c5',
        'lifecycle-c5@example.com', 'EndSoon', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000c6', 'lifecycle-c6',
        'lifecycle-c6@example.com', 'NoEndSuspending', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000c7', 'lifecycle-c7',
        'lifecycle-c7@example.com', 'EndFarSuspending', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000c8', 'lifecycle-c8',
        'lifecycle-c8@example.com', 'EndSoonSuspending', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000c9', 'lifecycle-c9',
        'lifecycle-c9@example.com', 'NoEnd', 'Suspended',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000000a', 'lifecycle-c10',
        'lifecycle-c10@example.com', 'WithSuspensionEnd', 'Suspended',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000000b', 'lifecycle-c11',
        'lifecycle-c11@example.com', 'EndFar', 'Suspended',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000000c', 'lifecycle-c12',
        'lifecycle-c12@example.com', 'EndSoon', 'Suspended',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000cd', 'lifecycle-c13',
        'lifecycle-c13@example.com', 'Deactivated', 'Inactive',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000ce', 'lifecycle-c14',
        'lifecycle-c14@example.com', 'DeactivatedReactivatable', 'Inactive',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (email) DO NOTHING;

-- Account status for basic users (user1-5 only).
-- Admin is excluded to allow testing of 404 when no status account row exists yet.
INSERT
INTO account_status (act_id, validity_period, created_by, updated_by)
SELECT a.act_id,
       tstzrange('2024-01-01 00:00:00+00'::timestamptz, NULL, '[)'),
       '00000000-0000-4000-8000-00000000a001',
       '00000000-0000-4000-8000-00000000a001'
FROM accounts a
WHERE a.external_id IN ('user1', 'user2', 'user3', 'user4', 'user5',
                        'user6', 'user7', 'user8', 'user9', 'user10')
ON CONFLICT (act_id) DO NOTHING;

INSERT
INTO account_status (act_id, validity_period, suspension_period, activation_at,
                     suspension_reason, suspension_subreason, suspension_comment,
                     deactivation_reason, deactivation_subreason, deactivation_comment,
                     reactivation_comment,
                     created_by, updated_by)
VALUES
    -- Case 1: INACTIVE, validity start in the future, never activated.
    ('00000000-0000-4000-8000-0000000000c1',
     tstzrange(now() + interval '30 days', NULL, '[)'),
     NULL,
     NULL,
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'E2E case 1',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 2: INACTIVE, validity already started but never activated.
    ('00000000-0000-4000-8000-0000000000c2',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     NULL,
     NULL,
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'E2E case 2',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 3: ACTIVE, no end date, no suspension.
    ('00000000-0000-4000-8000-0000000000c3',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     NULL,
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'E2E case 3',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 4: ACTIVE, end > 15 days, no suspension.
    ('00000000-0000-4000-8000-0000000000c4',
     tstzrange(now() - interval '30 days', now() + interval '30 days', '[)'),
     NULL,
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'E2E case 4',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 5: ACTIVE, end <= 15 days, no suspension.
    ('00000000-0000-4000-8000-0000000000c5',
     tstzrange(now() - interval '30 days', now() + interval '10 days', '[)'),
     NULL,
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'E2E case 5',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 6: ACTIVE, no end date, future suspension planned.
    ('00000000-0000-4000-8000-0000000000c6',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     tstzrange(now() + interval '10 days', now() + interval '20 days', '[)'),
     now() - interval '30 days',
     'Suspension Reason A', 'Suspension Sub-reason A.1', 'E2E case 6',
     NULL, NULL, NULL,
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 7: ACTIVE, end > 15 days, future suspension planned.
    ('00000000-0000-4000-8000-0000000000c7',
     tstzrange(now() - interval '30 days', now() + interval '30 days', '[)'),
     tstzrange(now() + interval '10 days', now() + interval '20 days', '[)'),
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'E2E case 7',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 8: ACTIVE, end <= 15 days, future suspension planned.
    ('00000000-0000-4000-8000-0000000000c8',
     tstzrange(now() - interval '30 days', now() + interval '10 days', '[)'),
     tstzrange(now() + interval '5 days', now() + interval '8 days', '[)'),
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'E2E case 8',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 9: SUSPENDED, no validity end, no suspension end (permanent suspension).
    ('00000000-0000-4000-8000-0000000000c9',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     tstzrange(now() - interval '5 days', NULL, '[)'),
     now() - interval '30 days',
     'Suspension Reason A', 'Suspension Sub-reason A.1', 'E2E case 9',
     NULL, NULL, NULL,
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 10: SUSPENDED, no validity end, suspension with explicit end.
    ('00000000-0000-4000-8000-00000000000a',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     tstzrange(now() - interval '5 days', now() + interval '30 days', '[)'),
     now() - interval '30 days',
     'Suspension Reason A', 'Suspension Sub-reason A.1', 'E2E case 10',
     NULL, NULL, NULL,
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 11: SUSPENDED, validity end > 15 days.
    ('00000000-0000-4000-8000-00000000000b',
     tstzrange(now() - interval '30 days', now() + interval '30 days', '[)'),
     tstzrange(now() - interval '5 days', now() + interval '20 days', '[)'),
     now() - interval '30 days',
     'Suspension Reason A', 'Suspension Sub-reason A.1', 'E2E case 11',
     NULL, NULL, NULL,
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 12: SUSPENDED, validity end <= 15 days.
    ('00000000-0000-4000-8000-00000000000c',
     tstzrange(now() - interval '30 days', now() + interval '10 days', '[)'),
     tstzrange(now() - interval '5 days', now() + interval '9 days', '[)'),
     now() - interval '30 days',
     'Suspension Reason A', 'Suspension Sub-reason A.1', 'E2E case 12',
     NULL, NULL, NULL,
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 13: INACTIVE, activated then deactivated (validity end already in the past).
    ('00000000-0000-4000-8000-0000000000cd',
     tstzrange(now() - interval '30 days', now() - interval '5 days', '[)'),
     NULL,
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'E2E case 13',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- Case 14: INACTIVE, deactivated with reason fields, dedicated to the API
    -- reactivation scenario (re-validating a deactivated account).
    ('00000000-0000-4000-8000-0000000000ce',
     tstzrange(now() - interval '30 days', now() - interval '5 days', '[)'),
     NULL,
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'E2E case 14',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (act_id) DO NOTHING;

-- One account per dialog group, with deterministic UUIDs for e2e targeting.
-- Each account exposes the minimum required state to trigger the listed dialogs.
INSERT
INTO accounts (act_id, external_id, email, lastname, firstname, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-0000000000d1', 'dialog-d1',
        'dialog-d1@example.com', 'ActivationDialogs', 'Inactive',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000d2', 'dialog-d2',
        'dialog-d2@example.com', 'SuspDeactDialogs', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000d3', 'dialog-d3',
        'dialog-d3@example.com', 'DeactImmediateDialog', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000d4', 'dialog-d4',
        'dialog-d4@example.com', 'ReactivImmediate', 'Suspended',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000d5', 'dialog-d5',
        'dialog-d5@example.com', 'ActScheduledDialog', 'Inactive',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000d6', 'dialog-d6',
        'dialog-d6@example.com', 'DeactScheduled', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000d7', 'dialog-d7',
        'dialog-d7@example.com', 'ModifyDeact', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000d8', 'dialog-d8',
        'dialog-d8@example.com', 'SuspScheduled', 'Active',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-0000000000d9', 'dialog-d9',
        'dialog-d9@example.com', 'ModifySusp', 'Suspended',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (email) DO NOTHING;

INSERT
INTO account_status (act_id, validity_period, suspension_period, activation_at,
                     suspension_reason, suspension_subreason, suspension_comment,
                     deactivation_reason, deactivation_subreason, deactivation_comment,
                     reactivation_comment,
                     created_by, updated_by)
VALUES
    -- D1: INACTIVE, validity start in the future.
    -- Unlocks: activation.immediate, activation.scheduled, suspension.scheduled, deactivation.scheduled
    ('00000000-0000-4000-8000-0000000000d1',
     tstzrange(now() + interval '30 days', NULL, '[)'),
     NULL,
     NULL,
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'Dialog test D1: activation dialogs',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- D2: ACTIVE, no end date, no suspension.
    -- Unlocks: suspension.immediate, suspension.scheduled, deactivation.immediate, deactivation.scheduled
    ('00000000-0000-4000-8000-0000000000d2',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     NULL,
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'Dialog test D2: suspension/deactivation immediate dialogs',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- D3: ACTIVE, no end date, no suspension.
    -- Unlocks: deactivation.immediate
    ('00000000-0000-4000-8000-0000000000d3',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     NULL,
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'Dialog test D3: deactivation.immediate dialog',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- D4: SUSPENDED, no validity end, no suspension end.
    -- Unlocks: reactivation.immediate
    ('00000000-0000-4000-8000-0000000000d4',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     tstzrange(now() - interval '5 days', NULL, '[)'),
     now() - interval '30 days',
     'Suspension Reason B', 'Suspension Sub-reason B.1', 'Dialog test D4: reactivation.immediate dialog',
     NULL, NULL, NULL,
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- D5: INACTIVE, validity start in the future.
    -- Unlocks: activation.immediate, activation.scheduled, suspension.scheduled, deactivation.scheduled
    ('00000000-0000-4000-8000-0000000000d5',
     tstzrange(now() + interval '30 days', NULL, '[)'),
     NULL,
     NULL,
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'Dialog test D5: activation.scheduled dialog',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- D6: ACTIVE, no end date, no suspension.
    -- Unlocks: deactivation.scheduled
    ('00000000-0000-4000-8000-0000000000d6',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     NULL,
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'Dialog test D6: deactivation.scheduled dialog',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- D7: ACTIVE, validity end in 7 days, no suspension.
    -- Unlocks: deactivation.modify (AccountDeactivatedWarningBanner)
    ('00000000-0000-4000-8000-0000000000d7',
     tstzrange(now() - interval '30 days', now() + interval '7 days', '[)'),
     NULL,
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'Dialog test D7: modify deactivation dialog',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- D8: ACTIVE, no end date, no suspension.
    -- Unlocks: suspension.scheduled
    ('00000000-0000-4000-8000-0000000000d8',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     NULL,
     now() - interval '30 days',
     NULL, NULL, NULL,
     'Deactivation Reason A', 'Deactivation Sub-reason A.1', 'Dialog test D8: suspension.scheduled dialog',
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001'),
    -- D9: SUSPENDED, suspension period with both start and end defined.
    -- The end uses a fixed absolute date so the modify dialog pre-fill can be asserted deterministically.
    -- Unlocks: suspension.modify (AccountSuspendedBanner)
    ('00000000-0000-4000-8000-0000000000d9',
     tstzrange(now() - interval '30 days', NULL, '[)'),
     tstzrange(now() - interval '10 days', '2099-12-31T00:00:00Z', '[)'),
     now() - interval '30 days',
     'Suspension Reason A', 'Suspension Sub-reason A.1', 'Dialog test D9: modify suspension dialog',
     NULL, NULL, NULL,
     NULL,
     '00000000-0000-4000-8000-00000000a001',
     '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (act_id) DO NOTHING;

-- Functional roles listed by the e2e scenarios of the roles page. The UUIDs are
-- deterministic so the scenarios can reference them directly.
INSERT
INTO roles (rol_id, code, name, description, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-00000000b001', 'ADMINISTRATOR', 'Administrator',
        'Manages user accounts, roles and system configuration.',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000b002', 'MANAGER', 'Manager',
        'Oversees team operations and approves organizational changes.',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000b003', 'OPERATOR', 'Operator',
        'Executes routine operational tasks across the platform.',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000b004', 'SUPPORT', 'Support',
        'Provides first-line assistance to end users.',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000b005', 'VIEWER', 'Viewer',
        'Read-only access to reports and dashboards.',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001'),
       ('00000000-0000-4000-8000-00000000b006', 'AUDITOR', 'Auditor',
        'Reviews compliance and security controls.',
        '00000000-0000-4000-8000-00000000a001',
        '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (code) DO NOTHING;

-- Create Organizational Unit tree
DO
$$
    DECLARE
        root_id          UUID;
        DECLARE admin_id UUID;
    BEGIN
        SELECT oun_id
        INTO root_id
        FROM organizational_units
        WHERE name = 'root'
        LIMIT 1;

        SELECT act_id
        INTO admin_id
        FROM accounts
        WHERE email = 'admin@example.com'
        LIMIT 1;

        -- =========================================================
        -- 1. LEVEL 1 - COMPANIES (direct children of root)
        -- =========================================================
        INSERT INTO organizational_units (oun_id, name, type, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-00000000000a', 'Company A', 'COMPANY', admin_id, admin_id),
               ('00000000-0000-4000-8000-00000000000b', 'Company B', 'COMPANY', admin_id, admin_id)
        ON CONFLICT (type, name) DO NOTHING;

        -- Link root to companies
        INSERT INTO organizational_unit_relations (our_id, parent_id, child_id, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-0000000000aa', root_id, '00000000-0000-4000-8000-00000000000a', admin_id,
                admin_id),
               ('00000000-0000-4000-8000-0000000000bb', root_id, '00000000-0000-4000-8000-00000000000b', admin_id,
                admin_id)
        ON CONFLICT (parent_id, child_id) DO NOTHING;

        -- =========================================================
        -- 2. LEVEL 2 - DIVISIONS
        -- =========================================================
        INSERT INTO organizational_units (oun_id, name, type, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-00000000000c', 'Division A1', 'DIVISION', admin_id, admin_id),
               ('00000000-0000-4000-8000-00000000000d', 'Division A2', 'DIVISION', admin_id, admin_id),
               ('00000000-0000-4000-8000-00000000000e', 'Division B1', 'DIVISION', admin_id, admin_id)
        ON CONFLICT (type, name) DO NOTHING;

        -- Link companies to divisions
        INSERT INTO organizational_unit_relations (our_id, parent_id, child_id, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-0000000000cc', '00000000-0000-4000-8000-00000000000a',
                '00000000-0000-4000-8000-00000000000c', admin_id, admin_id),
               ('00000000-0000-4000-8000-0000000000dd', '00000000-0000-4000-8000-00000000000a',
                '00000000-0000-4000-8000-00000000000d', admin_id, admin_id),
               ('00000000-0000-4000-8000-0000000000ee', '00000000-0000-4000-8000-00000000000b',
                '00000000-0000-4000-8000-00000000000e', admin_id, admin_id)
        ON CONFLICT (parent_id, child_id) DO NOTHING;

        -- =========================================================
        -- 3. LEVEL 3 - DEPARTMENTS
        -- =========================================================
        INSERT INTO organizational_units (oun_id, name, type, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-00000000000f', 'Dept A1-1', 'DEPARTMENT', admin_id, admin_id),
               ('00000000-0000-4000-8000-0000000000a1', 'Dept A1-2', 'DEPARTMENT', admin_id, admin_id),
               ('00000000-0000-4000-8000-0000000000b1', 'Dept A2-1', 'DEPARTMENT', admin_id, admin_id),
               ('00000000-0000-4000-8000-0000000000c1', 'Dept B1-1', 'DEPARTMENT', admin_id, admin_id)
        ON CONFLICT (type, name) DO NOTHING;

        -- Link divisions to departments
        INSERT INTO organizational_unit_relations (our_id, parent_id, child_id, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-0000000000ff', '00000000-0000-4000-8000-00000000000c',
                '00000000-0000-4000-8000-00000000000f', admin_id, admin_id),
               ('00000000-0000-4000-8000-000000000aa1', '00000000-0000-4000-8000-00000000000c',
                '00000000-0000-4000-8000-0000000000a1', admin_id, admin_id),
               ('00000000-0000-4000-8000-000000000bb1', '00000000-0000-4000-8000-00000000000d',
                '00000000-0000-4000-8000-0000000000b1', admin_id, admin_id),
               ('00000000-0000-4000-8000-000000000cc1', '00000000-0000-4000-8000-00000000000e',
                '00000000-0000-4000-8000-0000000000c1', admin_id, admin_id)
        ON CONFLICT (parent_id, child_id) DO NOTHING;

        -- =========================================================
        -- 4. LEVEL 4 - TEAMS
        -- =========================================================
        INSERT INTO organizational_units (oun_id, name, type, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-000000000dd1', 'Team Alpha', 'TEAM', admin_id, admin_id),
               ('00000000-0000-4000-8000-000000000ee1', 'Team Beta', 'TEAM', admin_id, admin_id),
               ('00000000-0000-4000-8000-000000000ff1', 'Team Gamma', 'TEAM', admin_id, admin_id),
               ('00000000-0000-4000-8000-00000000fff1', 'Team Delta', 'TEAM', admin_id, admin_id)
        ON CONFLICT (type, name) DO NOTHING;

        -- Link departments to teams
        INSERT INTO organizational_unit_relations (our_id, parent_id, child_id, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-00000000ddd1', '00000000-0000-4000-8000-00000000000f',
                '00000000-0000-4000-8000-000000000dd1', admin_id, admin_id),
               ('00000000-0000-4000-8000-000123456781', '00000000-0000-4000-8000-0000000000a1',
                '00000000-0000-4000-8000-000000000ee1', admin_id, admin_id),
               ('00000000-0000-4000-8000-0000000ffff1', '00000000-0000-4000-8000-0000000000b1',
                '00000000-0000-4000-8000-000000000ff1', admin_id, admin_id),
               ('00000000-0000-4000-8000-00000000dff1', '00000000-0000-4000-8000-0000000000c1',
                '00000000-0000-4000-8000-00000000fff1', admin_id, admin_id)
        ON CONFLICT (parent_id, child_id) DO NOTHING;

        -- =========================================================
        -- 5. MULTI-PARENT RELATIONS (DAG stress test cases)
        -- =========================================================

        -- Team Gamma has two parents (multi-parent scenario)
        INSERT INTO organizational_unit_relations (parent_id, child_id, created_by, updated_by)
        SELECT dep.oun_id, t.oun_id, admin_id, admin_id
        FROM organizational_units dep
                 JOIN organizational_units t ON TRUE
        WHERE dep.name = 'Dept A1-2'
          AND t.name = 'Team Gamma'
        ON CONFLICT (parent_id, child_id) DO NOTHING;

        -- Team Delta has two parents (multi-parent scenario)
        INSERT INTO organizational_unit_relations (parent_id, child_id, created_by, updated_by)
        SELECT dep.oun_id, t.oun_id, admin_id, admin_id
        FROM organizational_units dep
                 JOIN organizational_units t ON TRUE
        WHERE dep.name = 'Dept A2-1'
          AND t.name = 'Team Delta'
        ON CONFLICT (parent_id, child_id) DO NOTHING;


        -- =========================================================
        -- 6. Add user inside OU
        -- Each account holds a functional role within its organizational
        -- unit: administrator in root, manager in the companies, operator,
        -- support and viewer in the divisions, member in the teams. The
        -- auditor role is held nowhere so it stays deletable.
        -- =========================================================
        -- Admin in OU root
        INSERT INTO organizational_unit_accounts (oun_id, act_id, rol_id, created_by, updated_by)
        VALUES (root_id, admin_id, '00000000-0000-4000-8000-00000000b001', admin_id, admin_id);

        -- user1 in OU Company A
        INSERT INTO organizational_unit_accounts (oun_id, act_id, rol_id, created_by, updated_by)
        VALUES ((SELECT oun_id FROM organizational_units WHERE name = 'Company A'),
                (SELECT act_id FROM accounts WHERE external_id = 'user1'),
                '00000000-0000-4000-8000-00000000b002', admin_id,
                admin_id);

        -- user2 in OU Company B
        INSERT INTO organizational_unit_accounts (oun_id, act_id, rol_id, created_by, updated_by)
        VALUES ((SELECT oun_id FROM organizational_units WHERE name = 'Company B'),
                (SELECT act_id FROM accounts WHERE external_id = 'user2'),
                '00000000-0000-4000-8000-00000000b002', admin_id,
                admin_id);

        -- user3 in OU Division A1
        INSERT INTO organizational_unit_accounts (oun_id, act_id, rol_id, created_by, updated_by)
        VALUES ((SELECT oun_id FROM organizational_units WHERE name = 'Division A1'),
                (SELECT act_id FROM accounts WHERE external_id = 'user3'),
                '00000000-0000-4000-8000-00000000b003', admin_id,
                admin_id);

        -- user4 in OU Division A2
        INSERT INTO organizational_unit_accounts (oun_id, act_id, rol_id, created_by, updated_by)
        VALUES ((SELECT oun_id FROM organizational_units WHERE name = 'Division A2'),
                (SELECT act_id FROM accounts WHERE external_id = 'user4'),
                '00000000-0000-4000-8000-00000000b004', admin_id,
                admin_id);

        -- Insert all users in OU Team Beta
        INSERT INTO organizational_unit_accounts (oun_id, act_id, rol_id, created_by, updated_by)
        SELECT (SELECT oun_id FROM organizational_units WHERE name = 'Team Beta'),
               a.act_id,
               '00000000-0000-4000-8000-00000000f001', admin_id,
               admin_id
        FROM accounts a
        WHERE a.external_id IN (
                                'user1', 'user2', 'user3', 'user4', 'user5',
                                'user6', 'user7', 'user8', 'user9', 'user10'
            );

        -- Insert all lifecycle and dialog users in OU Team Alpha
        INSERT INTO organizational_unit_accounts (oun_id, act_id, rol_id, created_by, updated_by)
        SELECT (SELECT oun_id FROM organizational_units WHERE name = 'Team Alpha'),
               a.act_id,
               '00000000-0000-4000-8000-00000000f001', admin_id,
               admin_id
        FROM accounts a
        WHERE a.external_id IN (
                                'lifecycle-c1', 'lifecycle-c2', 'lifecycle-c3', 'lifecycle-c4', 'lifecycle-c5',
                                'lifecycle-c6', 'lifecycle-c7', 'lifecycle-c8', 'lifecycle-c9', 'lifecycle-c10',
                                'lifecycle-c11', 'lifecycle-c12', 'lifecycle-c13',
                                'dialog-d1', 'dialog-d2', 'dialog-d3', 'dialog-d4', 'dialog-d5', 'dialog-d6',
                                'dialog-d7', 'dialog-d8', 'dialog-d9'
            );


        -- user5 in OU Division B1
        INSERT INTO organizational_unit_accounts (oun_id, act_id, rol_id, created_by, updated_by)
        VALUES ((SELECT oun_id FROM organizational_units WHERE name = 'Division B1'),
                (SELECT act_id FROM accounts WHERE external_id = 'user5'),
                '00000000-0000-4000-8000-00000000b005', admin_id,
                admin_id);

        -- =========================================================
        -- 7. SUSPENDED ORGANIZATIONAL UNITS
        -- Currently-suspended OUs (one open-ended, one with an end date).
        -- suspension_period is expressed relatively to now() so the cases
        -- stay valid regardless of when the environment is rebuilt.
        -- =========================================================

        -- Suspended OU without end date (permanent suspension)
        INSERT INTO organizational_units (oun_id, name, type, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-0000000000e1', 'SuspendedOuNoEnd', 'COMPANY', admin_id, admin_id)
        ON CONFLICT (type, name) DO NOTHING;

        INSERT INTO organizational_unit_relations (our_id, parent_id, child_id, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-0000000000e2', root_id,
                '00000000-0000-4000-8000-0000000000e1', admin_id, admin_id)
        ON CONFLICT (parent_id, child_id) DO NOTHING;

        UPDATE organizational_unit_status
        SET suspension_period = tstzrange(now() - interval '5 days', NULL, '[)'),
            suspension_reason     = 'OU Suspension Reason',
            suspension_subreason  = 'OU Suspension Sub-reason',
            suspension_comment    = 'Suspended OU without end date'
        WHERE oun_id = '00000000-0000-4000-8000-0000000000e1';

        -- Suspended OU with an end date
        INSERT INTO organizational_units (oun_id, name, type, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-0000000000e3', 'SuspendedOuWithEnd', 'COMPANY', admin_id, admin_id)
        ON CONFLICT (type, name) DO NOTHING;

        INSERT INTO organizational_unit_relations (our_id, parent_id, child_id, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-0000000000e4', root_id,
                '00000000-0000-4000-8000-0000000000e3', admin_id, admin_id)
        ON CONFLICT (parent_id, child_id) DO NOTHING;

        UPDATE organizational_unit_status
        SET suspension_period = tstzrange(now() - interval '5 days', now() + interval '30 days', '[)'),
            suspension_reason     = 'OU Suspension Reason',
            suspension_subreason  = 'OU Suspension Sub-reason',
            suspension_comment    = 'Suspended OU with end date'
        WHERE oun_id = '00000000-0000-4000-8000-0000000000e3';

    END
$$;

-- Create group hierarchy, mirroring the organizational unit tree above.
-- UUIDs are deterministic so that e2e scenarios can target them directly
-- through /groups/{id}. Codes match the ^[a-zA-Z-_0-9]+$ pattern enforced
-- by the API, so a seeded group can be edited from the UI without tripping
-- the code format validation.
DO
$$
    DECLARE
        admin_id       UUID;
        user3_id       UUID;
        user4_id       UUID;
        root_id        UUID;
        company_a_id   UUID;
        division_a1_id UUID;
        dept_a1_1_id   UUID;
        linid_id       UUID;
    BEGIN
        SELECT act_id INTO admin_id FROM accounts WHERE email = 'admin@example.com' LIMIT 1;
        SELECT act_id INTO user3_id FROM accounts WHERE external_id = 'user3' LIMIT 1;
        SELECT act_id INTO user4_id FROM accounts WHERE external_id = 'user4' LIMIT 1;

        SELECT oun_id INTO root_id FROM organizational_units WHERE name = 'root' LIMIT 1;
        SELECT oun_id INTO company_a_id FROM organizational_units WHERE name = 'Company A' LIMIT 1;
        SELECT oun_id INTO division_a1_id FROM organizational_units WHERE name = 'Division A1' LIMIT 1;
        SELECT oun_id INTO dept_a1_1_id FROM organizational_units WHERE name = 'Dept A1-1' LIMIT 1;

        SELECT app_id INTO linid_id FROM applications WHERE code = 'LINID' LIMIT 1;

        -- =========================================================
        -- 1. LEVEL 1 - ROOT GROUPS (no parent group)
        -- =========================================================
        INSERT INTO groups (grp_id, parent_id, oun_id, app_id, code, name, description, email,
                            created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-000000009001', NULL, root_id, NULL,
                'all-staff', 'All Staff',
                'Every account of the organization.', 'all-staff@example.com',
                admin_id, admin_id),
               ('00000000-0000-4000-8000-000000009002', NULL, company_a_id, NULL,
                'it-department', 'IT Department',
                'Information technology department of Company A.', NULL,
                admin_id, admin_id),
               -- Every optional column left NULL: covers the empty cells of the
               -- groups list and the empty information cards of the details page.
               ('00000000-0000-4000-8000-000000009003', NULL, NULL, NULL,
                'guests', 'Guests',
                NULL, NULL,
                admin_id, admin_id)
        ON CONFLICT (code) DO NOTHING;

        -- =========================================================
        -- 2. LEVEL 2 - children of IT Department
        -- =========================================================
        INSERT INTO groups (grp_id, parent_id, oun_id, app_id, code, name, description, email,
                            created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-000000009004',
                '00000000-0000-4000-8000-000000009002', division_a1_id, linid_id,
                'developers', 'Developers',
                'Software development team.', 'developers@example.com',
                admin_id, admin_id),
               ('00000000-0000-4000-8000-000000009005',
                '00000000-0000-4000-8000-000000009002', division_a1_id, linid_id,
                'support', 'Support',
                'Level 1 and level 2 user support.', 'support@example.com',
                admin_id, admin_id)
        ON CONFLICT (code) DO NOTHING;

        -- =========================================================
        -- 3. LEVEL 3 - children of Developers
        -- Third level, so that the parent chain is deep enough to exercise
        -- the group closure paths.
        -- =========================================================
        INSERT INTO groups (grp_id, parent_id, oun_id, app_id, code, name, description, email,
                            created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-000000009006',
                '00000000-0000-4000-8000-000000009004', dept_a1_1_id, linid_id,
                'backend-developers', 'Backend Developers',
                'Developers working on the API.', 'backend-developers@example.com',
                admin_id, admin_id)
        ON CONFLICT (code) DO NOTHING;

        -- =========================================================
        -- 4. GROUP MEMBERSHIPS
        -- user3 belongs to two groups, so the groups card of the account
        -- details page has more than one row to display, sorted by name.
        -- lifecycle-c14 is left out of every group: it is the account the
        -- e2e scenarios use to cover the empty groups card.
        -- =========================================================
        INSERT INTO group_accounts (grp_id, act_id, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-000000009001', admin_id, admin_id, admin_id),
               ('00000000-0000-4000-8000-000000009001', user3_id, admin_id, admin_id),
               ('00000000-0000-4000-8000-000000009004', user3_id, admin_id, admin_id),
               ('00000000-0000-4000-8000-000000009005', user4_id, admin_id, admin_id)
        ON CONFLICT (grp_id, act_id) DO NOTHING;

    END
$$;

-- Applications with roles, enabled rules, a script and a claims template, whose
-- rights are read by the e2e scenarios. UUIDs are deterministic so that the
-- scenarios can target them directly through /applications/{id}. deployed_at stays
-- NULL: linid-api publishes the policies on OPA, as for any pending application.
DO
$$
    DECLARE
        admin_id      UUID := '00000000-0000-4000-8000-00000000a001';
        -- Text around the rules in the template opa-policy.rego.j2 of linid-api: it must
        -- stay identical, so that the API generates the same script from these rules.
        script_header TEXT := $rego$

import rego.v1

# Shared state contributed to by rule fragments through partial set rules.
# Fragments must only "contains" values into these sets; they must never reassign them.
signals contains signal if {
    some signal in []
}

roles contains role if {
    some role in []
}

$rego$;
        script_footer TEXT := $rego$
# Fixed resolution block owned by the template. Fragments must not redefine these rules.
default final_allow := false

final_allow if {
    not "force_disallow" in signals
    "force_allow" in signals
}

final_allow if {
    not "force_disallow" in signals
    not "force_allow" in signals
    "allow" in signals
}

result := {
    "allow": final_allow,
    "roles": roles
}
$rego$;
    BEGIN
        -- =========================================================
        -- 1. APPLICATIONS
        -- =========================================================
        INSERT INTO applications (app_id, code, name, description, domain, type, claims_template,
                                  claims_template_checksum, created_by, updated_by)
        SELECT seed.app_id::UUID, seed.code, seed.name, seed.description, seed.domain, 'OIDC', seed.claims_template,
               encode(sha256(convert_to(seed.claims_template, 'UTF8')), 'hex'), admin_id, admin_id
        FROM (VALUES ('00000000-0000-4000-8000-00000000e001', 'intranet', 'Intranet',
                      'Intranet of the organization.', 'Collaboration',
                      '{ "sub": {{ payload.external_id | tojson }}, "email": {{ payload.email | tojson }}, "roles": {{ roles | tojson }} }'),
                     ('00000000-0000-4000-8000-00000000e002', 'dev-platform', 'Development platform',
                      'Source code and continuous integration platform.', 'Engineering',
                      '{ "uid": {{ payload.external_id | tojson }}, "teams": {{ payload.organizational_units | tojson }}, "groups": {{ payload.groups | tojson }}, "allowed": {{ allow | tojson }} }'),
                     ('00000000-0000-4000-8000-00000000e003', 'helpdesk', 'Helpdesk',
                      'User support ticketing tool.', 'Support',
                      '{ "login": {{ payload.email | tojson }}, "allowed": {{ allow | tojson }}, "profiles": {{ roles | tojson }} }'))
                 AS seed (app_id, code, name, description, domain, claims_template)
        ON CONFLICT (code) DO NOTHING;

        -- =========================================================
        -- 2. APPLICATION ROLES
        -- =========================================================
        INSERT INTO application_roles (app_id, name, description, created_by, updated_by)
        VALUES ('00000000-0000-4000-8000-00000000e001', 'reader', 'Reads the intranet.', admin_id, admin_id),
               ('00000000-0000-4000-8000-00000000e001', 'editor', 'Publishes on the intranet.', admin_id, admin_id),
               ('00000000-0000-4000-8000-00000000e002', 'developer', 'Works on the projects.', admin_id, admin_id),
               ('00000000-0000-4000-8000-00000000e002', 'maintainer', 'Maintains the projects.', admin_id, admin_id),
               ('00000000-0000-4000-8000-00000000e003', 'agent', 'Handles the tickets.', admin_id, admin_id),
               ('00000000-0000-4000-8000-00000000e003', 'requester', 'Opens tickets.', admin_id, admin_id)
        ON CONFLICT (app_id, name) DO NOTHING;

        -- =========================================================
        -- 3. APPLICATION RULES
        -- The rules read the payload built by sync-api. helpdesk also
        -- covers force_allow, and force_disallow prevailing over allow.
        -- =========================================================
        INSERT INTO application_rules (app_id, code, description, priority, script, script_checksum, disabled,
                                       created_by, updated_by)
        SELECT seed.app_id::UUID, seed.code, seed.description, seed.priority, seed.script,
               encode(sha256(convert_to(seed.script, 'UTF8')), 'hex'), false, admin_id, admin_id
        FROM (VALUES ('00000000-0000-4000-8000-00000000e001', 'ALLOW_TEAM_BETA', 'Allows the members of Team Beta.', 1,
                      'signals contains "allow" if "Team Beta" in input.organizational_units'),
                     ('00000000-0000-4000-8000-00000000e001', 'ROLE_READER', 'Team Beta reads the intranet.', 2,
                      'roles contains "reader" if "Team Beta" in input.organizational_units'),
                     ('00000000-0000-4000-8000-00000000e001', 'ROLE_EDITOR', 'The developers publish.', 3,
                      'roles contains "editor" if "developers" in input.groups'),
                     ('00000000-0000-4000-8000-00000000e002', 'ALLOW_DEVELOPERS', 'Allows the developers.', 1,
                      E'signals contains "allow" if "developers" in input.groups\nroles contains "developer" if "developers" in input.groups'),
                     ('00000000-0000-4000-8000-00000000e002', 'ROLE_MAINTAINER', 'Division A1 maintains the projects.', 2,
                      'roles contains "maintainer" if "Division A1" in input.organizational_units'),
                     ('00000000-0000-4000-8000-00000000e003', 'ALLOW_STAFF', 'Allows the staff and the support.', 1,
                      E'signals contains "allow" if "all-staff" in input.groups\nsignals contains "allow" if "support" in input.groups\nroles contains "agent" if "support" in input.groups'),
                     ('00000000-0000-4000-8000-00000000e003', 'FORCE_ALLOW_USER5', 'Forces the access of user5.', 2,
                      E'signals contains "force_allow" if input.email == "user5@example.com"\nroles contains "requester" if input.email == "user5@example.com"'),
                     ('00000000-0000-4000-8000-00000000e003', 'FORCE_DISALLOW_DEVELOPERS', 'Refuses the developers.', 3,
                      'signals contains "force_disallow" if "developers" in input.groups'))
                 AS seed (app_id, code, description, priority, script)
        ON CONFLICT (app_id, code) DO NOTHING;

        -- =========================================================
        -- 4. APPLICATION SCRIPTS
        -- =========================================================
        UPDATE applications
        SET script          = rendered.script,
            script_checksum = encode(sha256(convert_to(rendered.script, 'UTF8')), 'hex')
        FROM (SELECT app.app_id,
                     'package authz["' || app.code || '"]' || script_header
                         || string_agg(E'\n' || rule.script || E'\n\n', '' ORDER BY rule.priority)
                         || script_footer AS script
              FROM applications app
                       JOIN application_rules rule ON rule.app_id = app.app_id
              WHERE app.app_id IN ('00000000-0000-4000-8000-00000000e001',
                                   '00000000-0000-4000-8000-00000000e002',
                                   '00000000-0000-4000-8000-00000000e003')
                AND NOT rule.disabled
              GROUP BY app.app_id, app.code) AS rendered
        WHERE applications.app_id = rendered.app_id
          AND applications.script IS NULL;
    END
$$;

-- Global roles of admin, the account of most e2e scenarios: it holds every
-- global role, so that row-level security lets it call every endpoint.
INSERT
INTO global_roles (act_id, role, created_by, updated_by)
SELECT '00000000-0000-4000-8000-00000000a001', role,
       '00000000-0000-4000-8000-00000000a001',
       '00000000-0000-4000-8000-00000000a001'
FROM unnest(ARRAY ['ADMINISTRATORS_MANAGER',
                   'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR',
                   'ORGANIZATIONAL_UNITS_ADMIN', 'ORGANIZATIONAL_UNITS_AUDITOR',
                   'GROUPS_ADMIN', 'GROUPS_AUDITOR',
                   'ROLES_ADMIN', 'ROLES_AUDITOR',
                   'APPLICATIONS_ADMIN', 'APPLICATIONS_AUDITOR']) AS role
ON CONFLICT (act_id, role) DO NOTHING;

-- admin also manages the root organizational unit, and so every organizational
-- unit: no global role lets it update an organizational unit, change its status
-- or attach accounts to it.
INSERT
INTO managers (oun_id, act_id, created_by, updated_by)
SELECT oun_id,
       '00000000-0000-4000-8000-00000000a001',
       '00000000-0000-4000-8000-00000000a001',
       '00000000-0000-4000-8000-00000000a001'
FROM organizational_units
WHERE name = 'root'
  AND type = 'root'
ON CONFLICT (resource_type, resource_id, act_id) DO NOTHING;

-- Managers of the row-level security scenarios: rls-ou-manager manages Company
-- B, which holds Division B1 and, through it, Dept B1-1 and Team Delta.
-- rls-group-manager manages IT Department, which holds the groups Developers,
-- Support and Backend Developers. rls-application-manager manages Intranet.
INSERT
INTO managers (oun_id, act_id, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-00000000c00c',
        '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (resource_type, resource_id, act_id) DO NOTHING;

INSERT
INTO managers (grp_id, act_id, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-000000009002', '00000000-0000-4000-8000-00000000c00d',
        '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (resource_type, resource_id, act_id) DO NOTHING;

INSERT
INTO managers (app_id, act_id, created_by, updated_by)
VALUES ('00000000-0000-4000-8000-00000000e001', '00000000-0000-4000-8000-00000000c00e',
        '00000000-0000-4000-8000-00000000a001', '00000000-0000-4000-8000-00000000a001')
ON CONFLICT (resource_type, resource_id, act_id) DO NOTHING;

-- admin also manages the seeded applications: no global role lets it manage the
-- rules and the roles of an application.
INSERT
INTO managers (app_id, act_id, created_by, updated_by)
SELECT app.app_id,
       '00000000-0000-4000-8000-00000000a001',
       '00000000-0000-4000-8000-00000000a001',
       '00000000-0000-4000-8000-00000000a001'
FROM applications app
WHERE app.app_id IN ('00000000-0000-4000-8000-00000000e001',
                     '00000000-0000-4000-8000-00000000e002',
                     '00000000-0000-4000-8000-00000000e003')
ON CONFLICT (resource_type, resource_id, act_id) DO NOTHING;
