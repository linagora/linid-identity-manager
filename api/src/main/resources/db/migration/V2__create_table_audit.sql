DO
$$
    BEGIN
        IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'linid_audit_trigger_role') THEN
            CREATE ROLE linid_audit_trigger_role NOLOGIN;
        END IF;
    END
$$;

GRANT CREATE ON SCHEMA public TO linid_audit_trigger_role;

-- f_audit() reads the author and the related rows of a change as linid_audit_trigger_role: the RLS policies of the
-- audited tables must not hide them. Also given when another LinID database created the role.
ALTER ROLE linid_audit_trigger_role BYPASSRLS;

CREATE TABLE audit
(
    aud_id     UUID PRIMARY KEY     DEFAULT gen_random_uuid(),
    table_name TEXT        NOT NULL,
    record_id  UUID        NOT NULL,
    operation  VARCHAR(10) NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
    payload    JSONB       NOT NULL,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    aud_seq    BIGINT      NOT NULL GENERATED ALWAYS AS IDENTITY
);

CREATE INDEX idx_audit_table_name_record_id_aud_seq ON audit (table_name, record_id, aud_seq);

CREATE OR REPLACE FUNCTION f_audit()
    RETURNS TRIGGER
    SECURITY DEFINER
    -- By default, the temporary tables of the session come first in the search path: a temporary table named audit
    -- would receive the audit records of the changes of this session.
    SET search_path = public, pg_temp
AS
$$
DECLARE
    -- NEW is NULL on DELETE and OLD is NULL on INSERT: the row is the one that exists.
    row_json           JSONB := to_jsonb(COALESCE(NEW, OLD));
    changed_by_json    JSONB;
    payload_json       JSONB;
    words              TEXT[];
    payload_key        TEXT;
    foreign_key_column TEXT;
    excluded_columns   TEXT[];
    foreign_key_value  UUID;
    related_table      TEXT;
    related_query      TEXT;
    related_json       JSONB;
    primary_key_column TEXT;
BEGIN
    -- The account calling the API, set for the transaction by the RLS context. Without any context (sync-api, SQL
    -- scripts), the account written in the row by an INSERT or an UPDATE. The system context (is_super_admin() without
    -- account) and a DELETE without context have no author: the row only holds its last editor.
    SELECT to_jsonb(a)
    INTO changed_by_json
    FROM accounts a
    WHERE a.act_id = COALESCE(
            current_account_id(),
            CASE
                WHEN TG_OP <> 'DELETE' AND NOT is_super_admin()
                    THEN COALESCE((row_json ->> 'updated_by')::UUID, (row_json ->> 'created_by')::UUID)
                END);

    payload_json := jsonb_build_object(
            'row', row_json,
            'changed_by', changed_by_json);

    FOR i IN 0 .. TG_NARGS - 1
        LOOP
            words := regexp_split_to_array(TG_ARGV[i], '=| -');
            payload_key := words[1];
            foreign_key_column := words[2];
            excluded_columns := words[3:];
            foreign_key_value := (row_json ->> foreign_key_column)::UUID;

            -- The foreign key on this column gives the related table and its referenced column.
            SELECT format('SELECT to_jsonb(t) - $2 FROM %s t WHERE t.%I = $1', c.confrelid::REGCLASS, referenced.attname),
                   related.relname
            INTO related_query, related_table
            FROM pg_constraint c
                     JOIN pg_class related ON related.oid = c.confrelid
                     JOIN pg_attribute referencing ON referencing.attrelid = c.conrelid AND referencing.attnum = c.conkey[1] -- name of the column in the current table
                     JOIN pg_attribute referenced ON referenced.attrelid = c.confrelid AND referenced.attnum = c.confkey[1] -- name of the column in the referenced table
            WHERE c.conrelid = TG_RELID
              AND c.contype = 'f'
              AND referencing.attname = foreign_key_column;

            EXECUTE related_query INTO related_json USING foreign_key_value, excluded_columns;

            -- On an ON DELETE CASCADE, this trigger runs once the related row is deleted: its latest version is read
            -- from its own audit records, usually its DELETE record: the cascade queues the triggers of the rows it
            -- removes, so they run after the audit trigger of the related table, which has already written it. The
            -- referenced column of every foreign key named by the trigger arguments is the primary key of the related
            -- table, stored in record_id. aud_seq, unlike changed_at, orders the records of a transaction.
            IF related_json IS NULL AND TG_OP = 'DELETE' AND foreign_key_value IS NOT NULL THEN
                SELECT (a.payload -> 'row') - excluded_columns
                INTO related_json
                FROM audit a
                WHERE a.table_name = related_table
                  AND a.record_id = foreign_key_value
                ORDER BY a.aud_seq DESC
                LIMIT 1;
            END IF;

            payload_json := payload_json || jsonb_build_object(payload_key, related_json);
        END LOOP;

    -- The primary key column gives the record_id.
    SELECT a.attname
    INTO primary_key_column
    FROM pg_constraint c
             JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = c.conkey[1]
    WHERE c.conrelid = TG_RELID
      AND c.contype = 'p';

    INSERT INTO audit(table_name, record_id, operation, payload)
    VALUES (TG_TABLE_NAME, (row_json ->> primary_key_column)::UUID, TG_OP, payload_json);

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

ALTER FUNCTION f_audit() OWNER TO linid_audit_trigger_role;

-- By default, PUBLIC can execute a function: any database account could attach this SECURITY DEFINER function to its
-- own temporary table and write forged audit records under any table name. Creating a trigger needs this privilege,
-- firing it does not: the audit triggers created by the migrations keep recording the changes of every account.
REVOKE EXECUTE ON FUNCTION f_audit() FROM PUBLIC;

-- The default privileges set by the deployment let the API database user, or a group role it belongs to, write in every
-- new table: it could forge or erase audit records. Only f_audit() writes here, as linid_audit_trigger_role: every other
-- role, PUBLIC included, loses these privileges. The owner of the table keeps its own: it could grant them back.
DO
$$
    DECLARE
        grantee_name TEXT;
    BEGIN
        FOR grantee_name IN
            SELECT DISTINCT CASE WHEN acl.grantee = 0 THEN 'PUBLIC' ELSE quote_ident(r.rolname) END
            FROM pg_class c
                     CROSS JOIN LATERAL aclexplode(c.relacl) acl
                     LEFT JOIN pg_roles r ON r.oid = acl.grantee
            WHERE c.oid = 'audit'::REGCLASS
              AND acl.grantee <> c.relowner
              AND r.rolname IS DISTINCT FROM 'linid_audit_trigger_role'
            LOOP
                EXECUTE format('REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON audit FROM %s', grantee_name);
            END LOOP;
    END
$$;

-- SELECT: on a cascaded DELETE, f_audit() reads the latest version of the deleted related row in the audit table.
GRANT SELECT, INSERT ON audit TO linid_audit_trigger_role;

COMMENT ON TABLE audit IS 'Audit table storing every INSERT, UPDATE and DELETE operation performed on the audited tables, the ones with a trigger executing f_audit().';

COMMENT ON COLUMN audit.aud_id IS 'Primary key. UUID automatically generated for each audit record.';
COMMENT ON COLUMN audit.table_name IS 'Name of the audited table where the change happened.';
COMMENT ON COLUMN audit.record_id IS 'Primary key of the changed row. Not enforced as a foreign key to preserve audit history when the source row is deleted.';
COMMENT ON COLUMN audit.operation IS 'Type of SQL operation that produced the audit record (INSERT, UPDATE or DELETE).';
COMMENT ON COLUMN audit.payload IS 'JSONB snapshot of the changed row (row), the account who performed the change (changed_by) and the related rows named by the trigger arguments.';
COMMENT ON COLUMN audit.changed_at IS 'Date and time when the change was recorded. Default is now(), the start time of the transaction: the records of a transaction share it. Stored in UTC (TIMESTAMPTZ).';
COMMENT ON COLUMN audit.aud_seq IS 'Order in which the audit records were written, including within a transaction. Generated by the database.';

COMMENT ON INDEX idx_audit_table_name_record_id_aud_seq IS 'Index on table name, row identifier and writing order to optimize the lookups of the history of a row, and of its latest version by f_audit() when the row is deleted by a cascade.';

COMMENT ON FUNCTION f_audit() IS 'Trigger function recording the changed row in the audit table, with the account calling the API (current_account_id()), or else, for an INSERT or an UPDATE outside a system context, the account found in its updated_by (or created_by) column, and the related rows named by the trigger arguments. On a DELETE, a related row already deleted (ON DELETE CASCADE) is read from its latest audit record, or null without any. The audited table needs a single-column UUID primary key.';
