INSERT INTO applications (code, name, description, domain, type, claims_template, claims_template_checksum)
SELECT 'LINID',
       'LINID - Identity Manager',
       'System identity manager application',
       'Security',
       'System',
       claims_template,
       -- Checksum of the default scopes, openid only, and of the claims template, computed like the API
       encode(sha256(convert_to(E'openid\n---\n' || claims_template, 'UTF8')), 'hex')
FROM (VALUES ('{
  "sub": {{ payload.external_id | tojson }},
  "email": {{ payload.email | tojson }}
}')) AS linid (claims_template);
