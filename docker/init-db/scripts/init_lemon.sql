CREATE TABLE IF NOT EXISTS lemonldap_accounts (
    username VARCHAR(255) NOT NULL PRIMARY KEY,
    password VARCHAR(255) NOT NULL,
    cn       VARCHAR(255),
    mail     VARCHAR(255),
    roles    VARCHAR(255)
);

INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('admin', 'password', 'admin name', 'admin@example.com', 'admin,user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('user1', 'password', 'user1 name', 'user1@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('user2', 'password', 'user2 name', 'user2@example.com', 'user');
-- Has a LinID account without any role, global or functional.
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('norole', 'password', 'norole name', 'norole@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-accounts-admin', 'password', 'rls-accounts-admin name', 'rls-accounts-admin@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-accounts-auditor', 'password', 'rls-accounts-auditor name', 'rls-accounts-auditor@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-ou-admin', 'password', 'rls-ou-admin name', 'rls-ou-admin@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-ou-auditor', 'password', 'rls-ou-auditor name', 'rls-ou-auditor@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-ou-manager', 'password', 'rls-ou-manager name', 'rls-ou-manager@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-groups-admin', 'password', 'rls-groups-admin name', 'rls-groups-admin@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-groups-auditor', 'password', 'rls-groups-auditor name', 'rls-groups-auditor@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-group-manager', 'password', 'rls-group-manager name', 'rls-group-manager@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-application-manager', 'password', 'rls-application-manager name', 'rls-application-manager@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-roles-admin', 'password', 'rls-roles-admin name', 'rls-roles-admin@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-roles-auditor', 'password', 'rls-roles-auditor name', 'rls-roles-auditor@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-applications-admin', 'password', 'rls-applications-admin name', 'rls-applications-admin@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-applications-auditor', 'password', 'rls-applications-auditor name', 'rls-applications-auditor@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('rls-administrators-manager', 'password', 'rls-administrators-manager name', 'rls-administrators-manager@example.com', 'user');
-- Declared SUPER_ADMIN by LINID_SUPER_ADMIN_SUB in the E2E environment.
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('superadmin', 'password', 'superadmin name', 'superadmin@example.com', 'user');
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('noaccount', 'password', 'noaccount name', 'noaccount@example.com', 'user');
-- Carries the email of admin on purpose: no LinID account has its subject, so the API must reject its tokens.
INSERT INTO lemonldap_accounts (username, password, cn, mail, roles) VALUES ('impostor', 'password', 'impostor name', 'admin@example.com', 'user');
