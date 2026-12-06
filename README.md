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
