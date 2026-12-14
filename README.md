# deps-examples

OpenTofu examples for the [deps](https://github.com/agent-0028/deps) module library.

## Layout

Infrastructure is split so prod and nonprod run the **same** stack code with different configuration:

```
terraform/
  modules/stack/     # shared implementation — all example resources live here
  prod/              # prod root module (separate remote state)
  nonprod/           # nonprod root module (separate remote state)
```

Each environment root module has four files:

| File | Role |
|---|---|
| `main.tf` | Provider, remote backend, and other global bootstrap |
| `variables.tf` | Input variables for this environment |
| `versions.tf` | The exact AWS provider version, with the committed `.terraform.lock.hcl` |
| `stack.tf` | Invokes `../modules/stack` with environment-specific values |

**prod** and **nonprod** differ only in what they pass to config and the stack — notably `env`, the backend state key, and values like `example_object_content`. Each environment calls the deps [config module](https://github.com/agent-0028/deps/tree/main/terraform/modules/config) in `stack.tf`, builds a `config` object from its outputs, and passes that into the shared stack module.

State is fully separated: each environment has its own S3 backend key under `terraform/prod/main.tf` and `terraform/nonprod/main.tf`.

## Examples that differ by environment

The stack is the same code in prod and nonprod, but some resources shouldn't exist everywhere. Those are switched with `count` on a value the root passes in, so the code stays shared:

```hcl
count = var.config.is_prod ? 1 : 0
```

### Dry-run example: `registered_domain`

The `registered_domain` module takes over a domain already registered with Route 53 Domains. A domain should be managed from exactly one place, and this repo doesn't own one, so its example in `terraform/modules/stack/registered-domain.tf` never creates anything:

```hcl
module "example_registered_domain" {
  count     = var.registered_domain_dry_run ? 0 : 1
  source    = "git::https://github.com/agent-0028/deps.git//terraform/modules/registered_domain?ref=main"
  providers = { aws = aws.us_east_1 }

  domain_name     = "example.com"
  name_servers    = module.example_hosted_zone.name_servers
  auto_renew      = true
  contact_privacy = true
  billing_privacy = true
}
```

`registered_domain_dry_run` defaults to `true` in both roots, so every pipeline run plans it to nothing. It still shows the wiring that's easy to get wrong, the `us-east-1` provider, and it breaks visibly if the module's interface changes. To see the full takeover, plan locally with it off, and never apply that plan:

```bash
cd terraform/prod
tofu plan -var 'registered_domain_dry_run=false'
```

`example.com` is reserved, so nobody can register it. Replace it with your own domain when you copy the example.

## Resolvable DNS for lower environments

Nonprod here is ephemeral: deployed to test a change, then destroyed. Its DNS still resolves publicly with `dig`, the same as prod's, through a chain of delegations:

```
sproutlandscapedesign.com                        (parent, managed elsewhere)
  └─ NS deps-examples      → prod zone's nameservers
deps-examples.sproutlandscapedesign.com          (prod zone)
  └─ NS nonprod            → nonprod zone's nameservers, created by nonprod
nonprod.deps-examples.sproutlandscapedesign.com  (nonprod zone)
```

**Nonprod zones are subdomains of prod's.** `hosted_zone` names the zone `<env>.<name>` outside prod, and records take names relative to their zone, so the same stack code builds `www.deps-examples...` in prod and `www.nonprod.deps-examples...` in nonprod.

**Nonprod manages its own delegation.** Every new hosted zone gets four random nameservers, so the delegation has to change whenever nonprod is redeployed. Nonprod creates the `nonprod` NS record in prod's zone itself, in `terraform/modules/stack/parent-delegation.tf`, pointing at its own zone's nameservers, and destroys it along with the zone. Prod never changes between nonprod cycles, and while nonprod is destroyed, no delegation is left pointing at nothing.

The order matters, and comes from the references. Route 53 rejects an NS record that delegates to its nameservers before they host a zone for that name, with `NS_DELEGATION_AUTHORITY_CHECK`. Because the record reads the zone's nameservers, OpenTofu creates the zone first and destroys the record first.

**Prod's zone must be delegated from its parent.** That's the one link this repo can't create: the parent domain is managed elsewhere. See [External dependencies](#external-dependencies). Without it, everything still deploys, but only queries sent straight to the zone's own nameservers get answers.

### Who owns what

Nonprod's state owns one record inside prod's zone, so the environments aren't fully separate. Each resource still has exactly one owner: prod's state owns the zone, and nonprod's owns the record. OpenTofu doesn't track the records inside a zone, so prod never sees nonprod's record as drift.

- **Prod never defines this record.** Prod leaves `parent_zone` null. If both defined it, Route 53 would refuse the second as already existing.
- **Prod's zone can't be deleted while nonprod is deployed.** Route 53 won't delete a zone that still holds records it didn't create itself, so destroying or replacing prod's zone fails until nonprod is destroyed.
- **If prod's zone is replaced, nonprod's `parent_zone` default goes stale.** Nonprod's next apply fails until the default has the new zone ID.
- **If nonprod's state is lost, its record is orphaned.** Destroying nonprod's zone by hand would then leave the record behind, delegating to nothing. Delete the record by hand too.
- **The wrong workspace fails safely.** Planning nonprod against other state tries to create the same record again, and Route 53 refuses it as a duplicate.

### Setting it up for your own domain

1. Use a subdomain of a domain you control as the prod zone's `name` in `terraform/modules/stack/hosted-zone.tf`.
2. Deploy prod. Copy its `zone_id`, `zone_name`, and `name_servers` outputs.
3. In the parent domain's zone, add an NS record for your subdomain, with the `name_servers` values.
4. Set the default of `parent_zone` in `terraform/nonprod/variables.tf` to prod's `zone_id` and `zone_name`, and deploy nonprod.

If prod's zone is ever replaced, its nameservers change, so the parent's NS record must be updated, and so must nonprod's `parent_zone`.

### Checking each link

```bash
# Parent → prod: should list the prod zone's four nameservers
dig +short NS deps-examples.sproutlandscapedesign.com

# Prod → nonprod, while nonprod is deployed: should list nonprod's four nameservers
dig +short NS nonprod.deps-examples.sproutlandscapedesign.com

# A nonprod record, while nonprod is deployed
dig +short TXT verify.nonprod.deps-examples.sproutlandscapedesign.com
```

Before the parent delegation exists, add `@<nameserver>` to send a query straight to a zone's nameservers, such as `@<a value from name_servers>` for the prod zone.

## Migrating records without replacement

Changing how a module sets a resource can make the provider want to replace it, even when the real object wouldn't change. Route 53 records are a common case: `dns_record` and `dns_alias` set fully qualified names, so a record created when they set relative names (`www` instead of `www.deps-examples...`) plans as a replacement.

A replacement deletes the record, then creates it again. In between the name doesn't exist, and a resolver that asks then can cache that answer for up to the zone's negative-caching TTL. If the apply fails between the two steps, the record stays gone.

`terraform/prod/record-name-migration.tf` avoids that with a state-only migration, which sends no writes to Route 53:

```hcl
removed {
  from = module.stack.module.example_dns_record
  lifecycle {
    destroy = false # forget it, don't delete it
  }
}

import {
  to = module.stack.module.example_verify_record.aws_route53_record.record
  id = "Z0813594HU1KQ77NR5DC_verify.deps-examples.sproutlandscapedesign.com_TXT"
}
```

- **`removed` drops the old address from state.** With `destroy = false`, the real record stays.
- **`import` adopts the same record at a new address**, with the fully qualified name the module now sets, so it plans with no changes.
- **The address has to change.** A `removed` block only accepts an address that's gone from the configuration, so the module call is renamed, here from `example_dns_record` to `example_verify_record`.
- **Import IDs** for Route 53 records are `<zone id>_<fully qualified name>_<type>`.
- **It only belongs in roots that have the old records.** Here that's prod. Nonprod's records are created fresh.

The prod plan shows each record as one forget and one import, and nothing to add or destroy. The file stays after the apply, as a record of what happened to those addresses.

## External dependencies

Things this repo relies on that it doesn't manage itself:

| Dependency | Managed in | Provides | Without it |
|---|---|---|---|
| NS record for `deps-examples` in the `sproutlandscapedesign.com` zone | The domain owner's private infrastructure, outside this repo | Public resolution of the prod zone, and through it the nonprod zone | Everything still deploys, but only queries sent straight to the zones' nameservers get answers |
| `deps-examples-bucket-for-state` S3 bucket | `terraform/init-terraform-state`, applied by hand | Remote state for both roots | Nothing can plan or apply |

Values that cross a boundary, such as nonprod's `parent_zone`, which comes from prod's outputs, are input variables in the root's `variables.tf`, with a description naming where they come from. See `AGENTS.md`.

## Repo and pipeline set up

* Change `terraform/nonprod/main.tf`:
    * change the bucket for state to one you own instead of `deps-examples-bucket-for-state`
    * specify a new key for state instead of `terraform-state/deps-examples-nonprod/tf`
* Change `terraform/prod/main.tf`:
    * change the bucket for state to one you own instead of `deps-examples-bucket-for-state`
    * specify a new key for state instead of `terraform-state/deps-examples-prod/tf`
* Create two GitHub Actions environments:
    * `prod`
    * `nonprod`
* Populate these secrets in both GitHub Action environments
    * `AWS_SECRET_ACCESS_KEY`
* Populate these environment variables in both GitHub Action environments
    * `AWS_ACCESS_KEY_ID`
    * `AWS_DEFAULT_REGION`

## Setup for local dev

The goal is to use local commands to verify a plan, and then use the GitHub Actions pipeline to actually apply it to create your infrastructure.

* Install [OpenTofu](https://opentofu.org) for your operating system.
* Initialize the backend for local dev:
    * `tofu init`

## Local Dev Cheat Sheet

### Non-prod

```
cd terraform/nonprod
tofu workspace select --or-create dev
tofu plan
```

### Prod

```
cd terraform/prod
tofu workspace select default
tofu plan
```

Format all Terraform in the tree from the repo root:

```
cd terraform
tofu fmt -recursive
```
