# Introduction

## 🎯 What is LinId Identity Manager?

**LinId Identity Manager** is an Identity and Access Management (IAM) platform designed to help organizations manage
users, permissions, and application access in a centralized and scalable way.

It allows you to define **who can access what**, across multiple applications, using structured configuration and
policy-based logic.

---

## 🧩 Core Concepts

LinId is built around a few key concepts:

### 👤 Users

Users represent individual identities within your organization.

They can:

* Be managed centrally
* Be attached to organizational units, holding a functional role in each of them
* Receive permissions dynamically
* Read their own permissions, which tell the interface what to show: their global roles and the organizational units,
  groups and applications they manage, including the child units of a managed unit, the child groups of a managed
  group and the groups of the managed units with their child groups

---

### 🏢 Organizational Units (OU)

Organizational Units are used to structure users logically.

They allow you to:

* Group users by department, team, or business unit
* Attach accounts, each holding a functional role within the unit
* Name managers, who do not need to be attached to the unit
* Apply consistent access rules across groups

---

### 👥 Groups

Groups are named entities identified by a unique code.

They can:

* Be nested under a parent group, without cycles: a group can never become an ancestor of itself
* Be attached to an organizational unit
* Be attached to an application
* Name managers, who do not need to be members of the group

A manager of an organizational unit, or of one of its parent units, who creates a group in this unit becomes a
manager of the new group.

---

### 🛡️ Functional Roles

Functional roles are named entities identified by a unique code.

They can:

* Represent a business responsibility or function
* Be held by an account within each organizational unit it is attached to
* Be used to derive technical roles and permissions through authorization rules

---

### 📦 Applications

Applications represent the systems connected to LinId.

For each application, you can:

* Define roles
* Name managers
* Configure authentication (OIDC)
* Specify required claims
* Control access rules

---

### 🏷️ Application Roles

Roles define what a user can do within an application.

They are:

* Application-specific
* Used to group permissions
* Assigned dynamically via policies

---

### 🔐 Authentication

LinId uses **OIDC (OpenID Connect)** for authentication.

It integrates with identity providers such as **LemonLDAP** and supports:

* Secure login flows
* Certificate-based configuration
* Custom claims mapping

---

### 🧠 Policy Engine (OPA)

LinId leverages **Open Policy Agent (OPA)** to dynamically generate permissions.

This allows you to:

* Define access rules using policies
* Automatically assign roles based on context
* Avoid hardcoded permission logic

---

## 🚀 What You Can Do with LinId

With LinId, you can:

* Centralize identity management across applications
* Automate user access provisioning
* Enforce consistent security policies
* Adapt access control dynamically using policies
* Integrate authentication with external providers

---

## 🏗️ How It Fits Together

At a high level:

1. Users are assigned to Organizational Units
2. Applications define roles and required claims
3. OPA policies determine which roles users receive
4. Authentication is handled via OIDC
5. Applications receive user identity and permissions through claims

---

## 🧪 Current Status

⚠️ LinId is currently under active development.

Some features may not be fully implemented or documented yet.

---

## ➡️ Next Steps

* To quickly try the application:
  👉 [demo](demo.md)

* To install LinId in your environment:
  👉 [installation/installation](../installation/installation.md)

* To understand how to use the platform:
  👉 [usage/overview](../usage/overview.md)
