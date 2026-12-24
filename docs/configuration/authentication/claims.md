# Claims Configuration

## 🎯 Purpose

Claims are pieces of information about a user that applications receive via OIDC tokens.

In **LinId Identity Manager**:

* Each application has **scopes**, standard OpenID Connect scopes that each add their standard claims, and a
  **specific claims template**, which adds the claims of the application only
* Claims are **computed from the payload of each account**, built from the data of the LinId database
* LinId uses **Jinja templates** to generate claims dynamically

> LinId does not handle authentication — it only manages **claims definitions**.

---

## 🧩 Core Concepts

### 👤 User Data

`sync-api` builds a **payload** for each account from the data of the LinId database:

* The `external_id`, `firstname`, `lastname` and `email` of the account
* Other data of the account, such as its Organizational Units (OU) and groups

The content of the payload is set by the `mapping` of `sync-data`
👉 [application/config-files](../application/config-files.md#-account-payloads--sync-data)

### 🏷️ Claims

A claim represents:

* A key-value pair that applications need
* Example: `{"role": "admin"}`, `{"department": "finance"}`

---

### 🪪 Standard Claims of the Scopes

The scopes of an application are standard scopes of OpenID Connect Core 1.0:

| Scope     | Standard claims it adds                                                 |
| --------- | ----------------------------------------------------------------------- |
| `openid`  | `sub`, the identifier of the account                                    |
| `profile` | `name`, `given_name`, `family_name`, and the other profile claims (5.4) |
| `email`   | `email`, `email_verified`                                               |
| `address` | `address`                                                               |
| `phone`   | `phone_number`, `phone_number_verified`                                 |

* Every application holds `openid`: the API adds it when a request omits it, and the UI does not offer it.
* The API stores the scopes in the order of this table, whatever the order they are given in.
* The claims of each scope are defined once per deployment, in the configuration of `sync-api`, and checked against
  OpenID Connect: each scope only gives its own claims, of their standard type, and a claim without value is left out
  👉 [application/config-files](../application/config-files.md#-claims-of-the-scopes--sync-datajobscopes)

---

### 📦 Application-Specific Claims

The specific claims template of each application defines:

* Which other claims the application **receives**, such as its roles
* How each claim is **computed from the payload of the account** and the roles returned by OPA

The claims of the application are the claims of each of its scopes, in the order of its scopes, then its specific
claims: a specific claim overrides a standard claim with the same name. A specific claim without value (`null` or an
empty string) is left out, and overrides nothing. An application that needs no other claim keeps the default specific
template, `{}`.

> This ensures applications only receive relevant information.

---

### 🧠 Claims Generation with Jinja

LinId uses **Jinja templates** to generate claim values dynamically.

The templates of the scopes and the specific claims template of an application are rendered for each account with
these variables:

| Variable  | Content                                                                    |
| --------- | -------------------------------------------------------------------------- |
| `payload` | Payload of the account, built from the `mapping` of `sync-data`            |
| `allow`   | `allow` returned by OPA, `true` or `false`                                 |
| `roles`   | Roles returned by OPA, a sorted list of role names, empty when it has none |

Example: the specific claims template of the `LINID` system application, which only has the `openid` scope: it
gives the claims LinId needs in its tokens. The API identifies the user by the `sub` claim, matched against the
`external_id` of the account: the template sets it itself, whatever the template of `openid`.

```jinja id="claims-example"
{
  "sub": {{ payload.external_id | tojson }},
  "email": {{ payload.email | tojson }}
}
```

* Every value is inserted with the `tojson` filter, without quotes: a string is correctly escaped, and a list stays a
  JSON array
* Loops / conditionals allowed for complex logic
* Output is rendered as a **JSON object for claims**

Example: an application with the `openid`, `profile` and `email` scopes, and this specific claims template:

```jinja
{
  "roles": {{ roles | tojson }}
}
```

gives, with the default templates of the scopes:

```json
{
  "sub": "jdoe",
  "name": "John Doe",
  "given_name": "John",
  "family_name": "Doe",
  "email": "jdoe@example.com",
  "email_verified": true,
  "roles": ["editor"]
}
```

The computation of the claims and its errors are described in
👉 [application/config-files](../application/config-files.md#-claims-template)

---

## ⚙️ How to Configure Claims in LinId

1. Choose the **standard OIDC scopes** of an application when creating it: `openid` is always added, and its specific
   claims template is `{}`
2. On its details page, the **Application scopes** section shows its standard OIDC scopes, `openid` included, and its
   specific scopes, which are its specific claims template. Its edit button changes both
3. Save the dialog

When the scopes or the specific template change, `sync-api` computes the claims of every account again at its next
cycle, for an application that is deployed. The **Recompute rights** button of the application starts this computation
at once.

> 🚧 TODO: Add screenshots

---

## 🔄 Example Workflow

1. Account `alice@example.com` exists in LinId
2. The account belongs to OU `Finance`
3. `sync-api` builds the payload of the account, with its `external_id`, its names, its `email` and its OUs
4. OPA evaluates the policy of application `PayrollApp` with this payload, and returns the roles of the account
5. `sync-api` renders the claims of the scopes of `PayrollApp`, then its specific claims template, with the payload and
   the roles
6. The rendered claims are stored in the `computed_rights` table of the LinId database

---

## 📝 Best Practices

* Only include **necessary claims** per application: choose only the scopes it needs
* Prefer a scope to a specific claim for a standard claim: its name and type are checked
* Keep Jinja templates **simple and maintainable**
* Use OU and roles to **dynamically control claims content**
* Document each claim template for **auditing and transparency**
* Test claims generation before integrating with production applications

---

## ➡️ Next Steps

* Configure application roles:
  👉 [application/config-files](../application/config-files.md)

* Integrate claims with policies (OPA):
  👉 [advanced/policies](../advanced/policies.md)
