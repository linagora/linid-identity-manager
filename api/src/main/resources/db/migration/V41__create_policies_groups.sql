-- Row-level security of the groups and of their accounts; the policies of their managers are in
-- V40__create_policies_managers.sql. The groups administrator manages every group; an OU manager manages the groups of
-- the organizational units they manage, with their descendants; a group manager manages their groups, with their
-- descendants, and their members, but only an OU manager moves a group, inside their scope. The policies call the
-- helpers without argument in a subquery, so that PostgreSQL evaluates them once per query, not once per row. An UPDATE
-- policy without WITH CHECK applies its USING clause to the new row too: a row cannot leave the caller's scope.

ALTER TABLE groups ENABLE ROW LEVEL SECURITY;

CREATE POLICY groups_select ON groups
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN', 'GROUPS_AUDITOR'))
        OR grp_id IN (SELECT managed_groups())
        -- A group of a managed unit or under a managed group is a managed group: these two conditions only matter for
        -- the row being inserted, which group_closures does not hold yet when the INSERT returns it.
        OR oun_id IN (SELECT managed_organizational_units())
        OR parent_id IN (SELECT managed_groups())
        -- The parent of a managed group is read, without being changed, so that the group can be updated.
        OR grp_id IN (SELECT parents_of_managed_groups())
        OR grp_id IN (SELECT grp_id
                      FROM group_accounts
                      WHERE act_id = (SELECT current_account_id()))
        OR app_id IN (SELECT managed_applications())
        OR ((SELECT has_global_role('ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'))
            AND EXISTS (SELECT 1
                        FROM group_accounts ga
                        WHERE ga.grp_id = groups.grp_id)));

COMMENT ON POLICY groups_select ON groups IS 'The SUPER_ADMIN and the groups administrators and auditors read every group; a manager reads the groups they manage, directly or through an organizational unit, with their descendants, and the parents of these groups; an application manager reads the groups linked to their applications; the accounts administrators and auditors read the groups holding accounts; any user reads the groups they belong to.';

-- Like tg_groups_check_move for a move, a manager creates a group in a unit or under a group they manage, and the
-- other position, when given, must be managed too: a group cannot be created where it cannot be moved.
CREATE POLICY groups_insert ON groups
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR ((oun_id IN (SELECT managed_organizational_units())
                OR parent_id IN (SELECT managed_groups()))
            AND (oun_id IS NULL OR oun_id IN (SELECT managed_organizational_units()))
            AND (parent_id IS NULL OR parent_id IN (SELECT managed_groups()))));

COMMENT ON POLICY groups_insert ON groups IS 'The SUPER_ADMIN and the groups administrators create every group; an OU manager creates groups in the organizational units they manage, with their descendants; a group manager creates children of the groups they manage; the organizational unit and the parent of the group, when given, must both be managed.';

CREATE POLICY groups_update ON groups
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR grp_id IN (SELECT managed_groups()));

COMMENT ON POLICY groups_update ON groups IS 'The SUPER_ADMIN and the groups administrators update every group; a manager updates the groups they manage, with their descendants. The trigger tg_groups_check_move controls the changes of organizational unit and of parent.';

CREATE POLICY groups_delete ON groups
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR oun_id IN (SELECT managed_organizational_units())
        OR parent_id IN (SELECT managed_groups()));

COMMENT ON POLICY groups_delete ON groups IS 'The SUPER_ADMIN and the groups administrators delete every group; an OU manager deletes the groups of the organizational units they manage, with their descendants; a group manager deletes the children of the groups they manage, but not the groups at the top of their scope.';

-- A policy cannot compare the old and new values of a row: this trigger controls the moves of a group.
CREATE OR REPLACE FUNCTION f_groups_check_move()
    RETURNS TRIGGER AS
$$
BEGIN
    -- Like the policies, the trigger leaves out the accounts that row-level security does not apply to: the owner of the
    -- table, the superusers and the BYPASSRLS accounts. pg_trigger_depth() > 1 leaves out the ON DELETE SET NULL of the
    -- foreign keys, run when the parent group or the organizational unit of the group is deleted.
    IF NOT row_security_active('groups')
        OR pg_trigger_depth() > 1
        OR (NEW.oun_id, NEW.parent_id) IS NOT DISTINCT FROM (OLD.oun_id, OLD.parent_id)
        OR is_super_admin()
        OR has_global_role('GROUPS_ADMIN') THEN
        RETURN NEW;
    END IF;

    -- Only an OU manager moves a group: a group of a unit they manage, or under a group of such a unit, such as a
    -- subgroup without organizational unit, to a unit or under a group they manage, without leaving their scope. A group
    -- manager does not move the groups they manage.
    IF (OLD.oun_id IN (SELECT managed_organizational_units())
            OR OLD.parent_id IN (SELECT c.descendant_id
                                 FROM group_closures c
                                          JOIN groups g ON g.grp_id = c.ancestor_id
                                 WHERE g.oun_id IN (SELECT managed_organizational_units()))) IS NOT TRUE
        OR (NEW.oun_id IN (SELECT managed_organizational_units())
            OR NEW.parent_id IN (SELECT managed_groups())) IS NOT TRUE
        OR (NEW.oun_id IS NOT NULL AND NEW.oun_id NOT IN (SELECT managed_organizational_units()))
        OR (NEW.parent_id IS NOT NULL AND NEW.parent_id NOT IN (SELECT managed_groups())) THEN
        RAISE EXCEPTION 'Moving this group is not allowed'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION f_groups_check_move() IS 'Trigger function that rejects a change of organizational unit or of parent of a group, unless the caller is the SUPER_ADMIN, a groups administrator, or an OU manager moving a group of an organizational unit they manage, or under a group of such an organizational unit, to an organizational unit or under a group they manage, without leaving their scope. A group manager does not move the groups they manage. The changes made by the foreign keys of groups, when the parent group or the organizational unit is deleted, and those of the accounts that row-level security does not apply to, are always allowed.';

CREATE TRIGGER tg_groups_check_move
    BEFORE UPDATE OF oun_id, parent_id
    ON groups
    FOR EACH ROW
EXECUTE FUNCTION f_groups_check_move();

COMMENT ON TRIGGER tg_groups_check_move ON groups IS 'Trigger that invokes f_groups_check_move() before each UPDATE of oun_id or parent_id, to control the moves of a group that the row-level security policies cannot.';

ALTER TABLE group_accounts ENABLE ROW LEVEL SECURITY;

CREATE POLICY group_accounts_select ON group_accounts
    FOR SELECT
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN', 'GROUPS_AUDITOR', 'ACCOUNTS_ADMIN', 'ACCOUNTS_AUDITOR'))
        OR grp_id IN (SELECT managed_groups())
        OR act_id = (SELECT current_account_id()));

COMMENT ON POLICY group_accounts_select ON group_accounts IS 'The SUPER_ADMIN, the groups and accounts administrators and auditors read every membership; a manager reads the memberships of the groups they manage, directly or through an organizational unit, with their descendants; any user reads their own.';

CREATE POLICY group_accounts_insert ON group_accounts
    FOR INSERT
    WITH CHECK ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR grp_id IN (SELECT managed_groups()));

COMMENT ON POLICY group_accounts_insert ON group_accounts IS 'The SUPER_ADMIN and the groups administrators add a member to every group; a manager to the groups they manage, directly or through an organizational unit, with their descendants.';

CREATE POLICY group_accounts_update ON group_accounts
    FOR UPDATE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR grp_id IN (SELECT managed_groups()));

COMMENT ON POLICY group_accounts_update ON group_accounts IS 'The SUPER_ADMIN and the groups administrators change every membership; a manager those of the groups they manage, directly or through an organizational unit, with their descendants, without moving them out of these groups.';

CREATE POLICY group_accounts_delete ON group_accounts
    FOR DELETE
    USING ((SELECT is_super_admin())
        OR (SELECT has_global_role('GROUPS_ADMIN'))
        OR grp_id IN (SELECT managed_groups()));

COMMENT ON POLICY group_accounts_delete ON group_accounts IS 'The SUPER_ADMIN and the groups administrators remove a member from every group; a manager from the groups they manage, directly or through an organizational unit, with their descendants.';

-- Only the SECURITY DEFINER closure functions of V15__create_table_groups.sql write the closures, which decide the
-- scope of the managers: with a single SELECT policy, every reader keeps reading them, and the API user writes none of
-- them.
ALTER TABLE group_closures ENABLE ROW LEVEL SECURITY;

CREATE POLICY group_closures_select ON group_closures
    FOR SELECT
    USING (true);

COMMENT ON POLICY group_closures_select ON group_closures IS 'Any user reads the closures of the groups; only the closure functions, which run with the rights of their owner, write them.';
