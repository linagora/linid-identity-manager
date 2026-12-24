-- =========================================================
-- ORGANIZATIONAL UNITS
-- =========================================================

CREATE TABLE organizational_units
(
    oun_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name             VARCHAR(255) NOT NULL,
    type             VARCHAR(100) NOT NULL,
    extra_parameters JSONB        NOT NULL DEFAULT '{}'::JSONB,
    created_by       UUID,
    updated_by       UUID,
    insert_date      TIMESTAMPTZ  NOT NULL DEFAULT now(),
    update_date      TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT uk_organizational_units_type_name UNIQUE (type, name)
);

CREATE TRIGGER tg_organizational_unit_set_update_date
    BEFORE UPDATE
    ON organizational_units
    FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

GRANT SELECT ON organizational_units TO linid_audit_trigger_role;

CREATE TRIGGER tg_organizational_units_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON organizational_units
    FOR EACH ROW
EXECUTE FUNCTION f_audit();

COMMENT ON TABLE organizational_units IS 'Stores all organizational units (nodes of the DAG).';

COMMENT ON COLUMN organizational_units.oun_id IS 'Primary key (UUID) of the organizational unit.';
COMMENT ON COLUMN organizational_units.name IS 'Human-readable name of the organizational unit.';
COMMENT ON COLUMN organizational_units.type IS 'Type of the organizational unit.';
COMMENT ON COLUMN organizational_units.extra_parameters IS 'JSONB column containing custom attributes and metadata defined by the deployment. Intended for customer-specific or integration-specific extensions that are not part of the standard data model.';
COMMENT ON COLUMN organizational_units.created_by IS 'Identifier of the creator of this record (user, service, or system).';
COMMENT ON COLUMN organizational_units.updated_by IS 'Identifier of the last updater of this record (user, service, or system).';
COMMENT ON COLUMN organizational_units.insert_date IS 'Date and time when the account record was created. Default is now(). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN organizational_units.update_date IS 'Date and time when the account record was last updated. Default is now(). Stored in UTC (TIMESTAMPTZ).';

COMMENT ON CONSTRAINT uk_organizational_units_type_name ON organizational_units IS 'Ensures that an organizational unit name is unique within a given organizational unit type.';

COMMENT ON TRIGGER tg_organizational_unit_set_update_date ON organizational_units IS 'Trigger that invokes the update_timestamp() function before each UPDATE to automatically set update_date to NOW().';
COMMENT ON TRIGGER tg_organizational_units_audit ON organizational_units IS 'Trigger that invokes f_audit() after every INSERT, UPDATE or DELETE on organizational_units to record the change in the audit table.';

-- =========================================================
-- RELATIONS (DIRECT EDGES)
-- =========================================================

CREATE TABLE organizational_unit_relations
(
    our_id      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    parent_id   UUID NOT NULL REFERENCES organizational_units (oun_id) ON DELETE CASCADE,
    child_id    UUID NOT NULL REFERENCES organizational_units (oun_id) ON DELETE CASCADE,
    created_by  UUID NOT NULL,
    updated_by  UUID NOT NULL,
    insert_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    update_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (parent_id <> child_id),
    UNIQUE (parent_id, child_id)
);

GRANT SELECT ON organizational_unit_relations TO linid_audit_trigger_role;

CREATE TRIGGER tg_organizational_unit_relations_audit
    AFTER INSERT OR UPDATE OR DELETE
    ON organizational_unit_relations
    FOR EACH ROW
EXECUTE FUNCTION f_audit('parent=parent_id', 'child=child_id');

CREATE INDEX idx_organizational_unit_relations_child_id ON organizational_unit_relations (child_id);

COMMENT ON TABLE organizational_unit_relations IS 'Stores direct parent-child relationships. This is the source of truth for the graph structure.';

COMMENT ON COLUMN organizational_unit_relations.our_id IS 'Primary key (UUID) of the organizational unit relation.';
COMMENT ON COLUMN organizational_unit_relations.parent_id IS 'Parent organizational unit ID.';
COMMENT ON COLUMN organizational_unit_relations.child_id IS 'Child organizational unit ID.';
COMMENT ON COLUMN organizational_unit_relations.created_by IS 'Identifier of the creator of this record (user, service, or system).';
COMMENT ON COLUMN organizational_unit_relations.updated_by IS 'Identifier of the last updater of this record (user, service, or system).';
COMMENT ON COLUMN organizational_unit_relations.insert_date IS 'Date and time when the account record was created. Default is now(). Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN organizational_unit_relations.update_date IS 'Date and time when the account record was last updated. Default is now(). Stored in UTC (TIMESTAMPTZ).';

COMMENT ON TRIGGER tg_organizational_unit_relations_audit ON organizational_unit_relations IS 'Trigger that invokes f_audit() after every INSERT, UPDATE or DELETE on organizational_unit_relations to record the change, with the related parent and child organizational units, in the audit table.';
COMMENT ON INDEX idx_organizational_unit_relations_child_id IS 'Index on child organizational unit identifier to optimize lookups and joins on organizational_unit_relations by child, such as the walk up to the ancestors of a unit.';

-- =========================================================
-- CLOSURE TABLE
-- =========================================================

CREATE TABLE organizational_unit_closures
(
    ancestor_id   UUID NOT NULL,
    descendant_id UUID NOT NULL,
    depth         INT  NOT NULL CHECK (depth >= 0),
    PRIMARY KEY (ancestor_id, descendant_id),
    FOREIGN KEY (ancestor_id) REFERENCES organizational_units (oun_id) ON DELETE CASCADE,
    FOREIGN KEY (descendant_id) REFERENCES organizational_units (oun_id) ON DELETE CASCADE
);

CREATE INDEX idx_ou_closure_ancestor ON organizational_unit_closures (ancestor_id);
CREATE INDEX idx_ou_closure_descendant ON organizational_unit_closures (descendant_id);

COMMENT ON TABLE organizational_unit_closures IS 'Closure table storing all ancestor-descendant relationships for fast read queries.';

COMMENT ON COLUMN organizational_unit_closures.ancestor_id IS 'Ancestor node ID in the hierarchy.';
COMMENT ON COLUMN organizational_unit_closures.descendant_id IS 'Descendant node ID in the hierarchy.';
COMMENT ON COLUMN organizational_unit_closures.depth IS 'Distance between ancestor and descendant (0 = self, 1 = direct relation).';

-- The closure functions run with the rights of their owner (SECURITY DEFINER): the row-level security of the caller
-- must hide no relation from them, otherwise the paths would be wrong. By default, PUBLIC can execute a function: any
-- database account could attach them to its own table, or call them, and forge closure rows. Creating a trigger needs
-- this privilege, firing it does not: the triggers created by the migrations keep maintaining the closures.

-- =========================================================
-- 1. SELF CLOSURE (depth = 0)
-- =========================================================

CREATE OR REPLACE FUNCTION organizational_unit_self_closures()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
BEGIN
    INSERT INTO organizational_unit_closures (ancestor_id, descendant_id, depth)
    VALUES (NEW.oun_id, NEW.oun_id, 0)
    ON CONFLICT DO NOTHING;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

REVOKE EXECUTE ON FUNCTION organizational_unit_self_closures() FROM PUBLIC;

CREATE TRIGGER trg_ou_self_closure
    AFTER INSERT ON organizational_units
    FOR EACH ROW
EXECUTE FUNCTION organizational_unit_self_closures();

-- =========================================================
-- 2. INSERT RELATION → UPDATE CLOSURE
-- =========================================================

CREATE OR REPLACE FUNCTION organizational_unit_closures_insert()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
BEGIN
    -- trg_ou_relation_hierarchy_lock holds the lock of the organizational unit hierarchy: each statement below reads
    -- what was committed while waiting for it.

    -- Cycle detection
    IF EXISTS (
        SELECT 1
        FROM organizational_unit_closures
        WHERE ancestor_id = NEW.child_id
          AND descendant_id = NEW.parent_id
    ) THEN
        RAISE EXCEPTION 'Cycle detected: % -> %', NEW.parent_id, NEW.child_id
            USING ERRCODE = 'check_violation';
    END IF;

    -- Direct relation
    INSERT INTO organizational_unit_closures (ancestor_id, descendant_id, depth)
    VALUES (NEW.parent_id, NEW.child_id, 1)
    ON CONFLICT DO NOTHING;

    -- Transitive closure propagation
    INSERT INTO organizational_unit_closures (ancestor_id, descendant_id, depth)
    SELECT DISTINCT
        p.ancestor_id,
        c.descendant_id,
        p.depth + c.depth + 1
    FROM organizational_unit_closures p
             JOIN organizational_unit_closures c
                  ON p.descendant_id = NEW.parent_id
                      AND c.ancestor_id = NEW.child_id
    ON CONFLICT DO NOTHING;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

REVOKE EXECUTE ON FUNCTION organizational_unit_closures_insert() FROM PUBLIC;

CREATE TRIGGER trg_ou_relation_insert
    AFTER INSERT ON organizational_unit_relations
    FOR EACH ROW
EXECUTE FUNCTION organizational_unit_closures_insert();

-- =========================================================
-- 3. REBUILD THE ANCESTOR PATHS OF ORGANIZATIONAL UNITS
-- =========================================================

CREATE OR REPLACE FUNCTION organizational_unit_closures_rebuild(organizational_unit_ids UUID[])
    RETURNS VOID
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
BEGIN
    DELETE FROM organizational_unit_closures
    WHERE descendant_id = ANY (organizational_unit_ids)
      AND depth > 0;

    INSERT INTO organizational_unit_closures (ancestor_id, descendant_id, depth)
    WITH RECURSIVE paths AS (
        SELECT parent_id AS ancestor_id,
               child_id  AS descendant_id,
               1         AS depth
        FROM organizational_unit_relations
        WHERE child_id = ANY (organizational_unit_ids)
        UNION
        SELECT r.parent_id,
               p.descendant_id,
               p.depth + 1
        FROM paths p
                 JOIN organizational_unit_relations r ON r.child_id = p.ancestor_id
        WHERE p.depth < (SELECT count(*) FROM organizational_units)
    )
    SELECT ancestor_id, descendant_id, MIN(depth)
    FROM paths
    WHERE ancestor_id <> descendant_id
    GROUP BY ancestor_id, descendant_id;
END;
$$ LANGUAGE plpgsql;

REVOKE EXECUTE ON FUNCTION organizational_unit_closures_rebuild(UUID[]) FROM PUBLIC;

COMMENT ON FUNCTION organizational_unit_closures_rebuild(UUID[]) IS 'Recomputes from organizational_unit_relations every ancestor path of the given organizational units, keeping the shortest depth when several paths join the same ancestor.';

-- =========================================================
-- 4. DELETE RELATION → REBUILD IMPACTED PATHS
-- =========================================================

CREATE OR REPLACE FUNCTION organizational_unit_closures_delete()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
BEGIN
    -- Under the same lock as organizational_unit_closures_insert(), also taken by trg_ou_hierarchy_lock when the
    -- relation is deleted with an organizational unit.

    -- Only the ancestors of the child and of its descendants can change.
    PERFORM organizational_unit_closures_rebuild(ARRAY(
        SELECT descendant_id
        FROM organizational_unit_closures
        WHERE ancestor_id = OLD.child_id
    ));

    RETURN OLD;
END;
$$ LANGUAGE plpgsql;

REVOKE EXECUTE ON FUNCTION organizational_unit_closures_delete() FROM PUBLIC;

COMMENT ON FUNCTION organizational_unit_closures_delete() IS 'Trigger function that rebuilds the ancestor paths of the child organizational unit and of its descendants after a relation is deleted, keeping the paths still supported by another parent, under the lock of the organizational unit hierarchy.';

CREATE TRIGGER trg_ou_relation_delete
    AFTER DELETE ON organizational_unit_relations
    FOR EACH ROW
EXECUTE FUNCTION organizational_unit_closures_delete();

-- =========================================================
-- 5. LOCK OF THE HIERARCHY → ONE CHANGE AT A TIME
-- =========================================================

-- The deletion of an organizational unit deletes its relations.
CREATE TRIGGER trg_ou_hierarchy_lock
    BEFORE DELETE ON organizational_units
    FOR EACH STATEMENT
EXECUTE FUNCTION hierarchy_lock('organizational_unit_closures');

CREATE TRIGGER trg_ou_relation_hierarchy_lock
    BEFORE INSERT OR DELETE ON organizational_unit_relations
    FOR EACH STATEMENT
EXECUTE FUNCTION hierarchy_lock('organizational_unit_closures');

COMMENT ON TRIGGER trg_ou_hierarchy_lock ON organizational_units IS 'Trigger that invokes hierarchy_lock() before each DELETE, which also deletes the relations of the organizational unit, to take the lock of the organizational unit hierarchy before any organizational unit is locked.';
COMMENT ON TRIGGER trg_ou_relation_hierarchy_lock ON organizational_unit_relations IS 'Trigger that invokes hierarchy_lock() before each INSERT or DELETE, to take the lock of the organizational unit hierarchy before any organizational unit is locked.';

-- =========================================================
-- 6. HIERARCHY PATHS (PRECOMPUTED)
-- =========================================================

-- Walking up the relations on every read of organizational_units_view is costly under row-level security: the paths
-- are computed once, when an organizational unit is created or a relation is added or removed.

CREATE TABLE organizational_unit_paths
(
    oun_id          UUID PRIMARY KEY REFERENCES organizational_units (oun_id) ON DELETE CASCADE,
    hierarchy_paths JSONB NOT NULL DEFAULT '[[]]'::JSONB
);

COMMENT ON TABLE organizational_unit_paths IS 'Precomputed hierarchy paths of each organizational unit, maintained by the triggers of organizational_units and organizational_unit_relations.';

COMMENT ON COLUMN organizational_unit_paths.oun_id IS 'Primary key (UUID) of the organizational unit. ON DELETE CASCADE removes the paths with the organizational unit.';
COMMENT ON COLUMN organizational_unit_paths.hierarchy_paths IS 'JSON array of every hierarchy path of the organizational unit. Each path is an array of the identifiers of its ancestors, ordered from the top-most ancestor (a unit without parent, normally the root) down to its parent. The paths are sorted by their identifiers. A unit without parent gets a single empty path: [[]].';

CREATE OR REPLACE FUNCTION organizational_unit_paths_rebuild(organizational_unit_ids UUID[])
    RETURNS VOID
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
BEGIN
    INSERT INTO organizational_unit_paths (oun_id, hierarchy_paths)
    WITH RECURSIVE ancestors AS (
        SELECT u.oun_id AS start_id,
               u.oun_id AS oun_id,
               ARRAY []::UUID[] AS path
        FROM organizational_units u
        WHERE u.oun_id = ANY (organizational_unit_ids)
        UNION ALL
        SELECT a.start_id,
               r.parent_id,
               r.parent_id || a.path
        FROM ancestors a
                 JOIN organizational_unit_relations r
                      ON r.child_id = a.oun_id
        -- Stops the recursion on a hierarchy that loops, which the cycle detection of the closures should prevent.
        WHERE r.parent_id <> a.start_id
          AND NOT r.parent_id = ANY (a.path)
    ),
    -- A path is complete when it reaches a unit without parent.
    complete_paths AS (
        SELECT a.start_id, a.path
        FROM ancestors a
        WHERE NOT EXISTS (
            SELECT 1
            FROM organizational_unit_relations r
            WHERE r.child_id = a.oun_id
        )
    )
    SELECT u.oun_id,
           COALESCE(JSONB_AGG(TO_JSONB(p.path) ORDER BY p.path) FILTER (WHERE p.start_id IS NOT NULL), '[]'::JSONB)
    FROM organizational_units u
             LEFT JOIN complete_paths p
                       ON p.start_id = u.oun_id
    WHERE u.oun_id = ANY (organizational_unit_ids)
    GROUP BY u.oun_id
    ON CONFLICT (oun_id) DO UPDATE SET hierarchy_paths = EXCLUDED.hierarchy_paths;
END;
$$ LANGUAGE plpgsql;

REVOKE EXECUTE ON FUNCTION organizational_unit_paths_rebuild(UUID[]) FROM PUBLIC;

COMMENT ON FUNCTION organizational_unit_paths_rebuild(UUID[]) IS 'Recomputes from organizational_unit_relations the hierarchy paths of the given organizational units. A deleted organizational unit is ignored.';

CREATE OR REPLACE FUNCTION organizational_unit_paths_refresh()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = public, pg_temp
AS
$$
DECLARE
    changed_id UUID;
BEGIN
    IF TG_TABLE_NAME = 'organizational_units' THEN
        changed_id := NEW.oun_id;
    ELSIF TG_OP = 'DELETE' THEN
        changed_id := OLD.child_id;
    ELSE
        changed_id := NEW.child_id;
    END IF;

    -- Only the paths of the changed unit and of its descendants go through the changed relation. The unit itself is
    -- listed apart: its self closure may not be inserted yet. When an organizational unit is deleted, the closures of
    -- its descendants may already be gone, but each of its children is refreshed by the deletion of its own relation.
    PERFORM organizational_unit_paths_rebuild(ARRAY [changed_id] || ARRAY(
        SELECT descendant_id
        FROM organizational_unit_closures
        WHERE ancestor_id = changed_id
    ));

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

REVOKE EXECUTE ON FUNCTION organizational_unit_paths_refresh() FROM PUBLIC;

COMMENT ON FUNCTION organizational_unit_paths_refresh() IS 'Trigger function that recomputes the hierarchy paths of a created organizational unit, or of the child of an added or removed relation and of its descendants, under the lock of the organizational unit hierarchy for the relations.';

CREATE TRIGGER trg_ou_paths_init
    AFTER INSERT ON organizational_units
    FOR EACH ROW
EXECUTE FUNCTION organizational_unit_paths_refresh();

CREATE TRIGGER trg_ou_relation_paths_refresh
    AFTER INSERT OR UPDATE OR DELETE ON organizational_unit_relations
    FOR EACH ROW
EXECUTE FUNCTION organizational_unit_paths_refresh();

COMMENT ON TRIGGER trg_ou_paths_init ON organizational_units IS 'Trigger that invokes organizational_unit_paths_refresh() after each INSERT, to store the single empty hierarchy path of a new organizational unit.';
COMMENT ON TRIGGER trg_ou_relation_paths_refresh ON organizational_unit_relations IS 'Trigger that invokes organizational_unit_paths_refresh() after each INSERT, UPDATE or DELETE, to recompute the hierarchy paths of the child organizational unit and of its descendants.';
