-- UNION, not UNION ALL: an organizational unit or a group reached through several paths (several managed ancestors,
-- a group managed both directly and through its organizational unit) must appear once.
CREATE OR REPLACE VIEW account_permissions_view WITH (security_invoker = true) AS
SELECT act_id::TEXT || ':GLOBAL_ROLE:' || role AS id,
       act_id,
       'GLOBAL_ROLE'                           AS type,
       role                                    AS value
FROM global_roles
UNION
SELECT m.act_id::TEXT || ':ORGANIZATIONAL_UNIT:' || c.descendant_id,
       m.act_id,
       'ORGANIZATIONAL_UNIT',
       c.descendant_id::TEXT
FROM organizational_unit_managers m
         JOIN organizational_unit_closures c ON c.ancestor_id = m.oun_id
UNION
SELECT m.act_id::TEXT || ':GROUP:' || c.descendant_id,
       m.act_id,
       'GROUP',
       c.descendant_id::TEXT
FROM group_managers m
         JOIN group_closures c ON c.ancestor_id = m.grp_id
UNION
SELECT m.act_id::TEXT || ':GROUP:' || gc.descendant_id,
       m.act_id,
       'GROUP',
       gc.descendant_id::TEXT
FROM organizational_unit_managers m
         JOIN organizational_unit_closures oc ON oc.ancestor_id = m.oun_id
         JOIN groups g ON g.oun_id = oc.descendant_id
         JOIN group_closures gc ON gc.ancestor_id = g.grp_id
UNION
SELECT act_id::TEXT || ':APPLICATION:' || app_id,
       act_id,
       'APPLICATION',
       app_id::TEXT
FROM application_managers;

COMMENT ON VIEW account_permissions_view IS 'Provides the permissions of each account, one row per permission: its global roles, and the organizational units, groups and applications it manages, inherited ones included (the child organizational units of a managed unit, the child groups of a managed group, the groups of the managed organizational units with their child groups). A permission reached through several paths appears once. The SUPER_ADMIN, declared by configuration, is not stored and does not appear. The API always filters this view on the account of the caller: row-level security alone would let an administrators manager read the permissions of other accounts. The view runs with the rights of its caller (security_invoker): every row-level security policy on global_roles, organizational_unit_managers, group_managers, application_managers, organizational_unit_closures, group_closures or groups must let an account read its own global roles and manager rows, and the closure and group rows below the organizational units and groups it manages, otherwise its inherited permissions silently disappear.';

COMMENT ON COLUMN account_permissions_view.id IS 'Synthetic row identifier: concatenation of act_id, type and value, separated by colons. Unique per (account, type, value) triple.';
COMMENT ON COLUMN account_permissions_view.act_id IS 'Identifier of the account holding the permission.';
COMMENT ON COLUMN account_permissions_view.type IS 'Type of the permission: GLOBAL_ROLE, ORGANIZATIONAL_UNIT, GROUP or APPLICATION.';
COMMENT ON COLUMN account_permissions_view.value IS 'Global role held by the account for the GLOBAL_ROLE type; otherwise identifier of the managed organizational unit, group or application.';
