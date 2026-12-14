# Instructions for AI Coding Agents

This is a Terraform infrastructure project.

It is an "examples" repository for the [deps](https://github.com/agent-0028/deps) repository.

We are using OpenTofu, so the command line tool is `tofu`.

OpenTofu v1.11.1 is compatible with Terraform v1.5.7 and earlier versions.

Many examples online will use the official Terraform command line client,  `terraform`.

## Principles

The goal with this project is to utilize the GitHub Actions pipeline as much as possible.

Coding agents and humans should avoid running `tofu apply` or `tofu destroy` locally.

Instead, code should be merged and pushed to GitHub and run using GitHub Actions through the web console.

## Stack abstraction

This repo applies application-style thinking to Terraform: **one shared implementation, environment-specific configuration**.

- `terraform/modules/stack/` holds all example infrastructure. Both environments invoke this local module.
- `terraform/prod/` and `terraform/nonprod/` are thin root modules. They run identical stack code; only inputs differ.
- Each root module uses four files:
  - `main.tf` — provider, remote backend, and global bootstrap only (backend cannot live in a child module).
  - `variables.tf` — root-level variables.
  - `versions.tf` — the exact AWS provider version, with `.terraform.lock.hcl` beside it.
  - `stack.tf` — the deps config module call, the `module "stack"` call with a `config` object, and output forwarding.
- The stack module takes a `config` object (built from `module.config` outputs) and `example_object_content`. It does not call the config module itself — prod and nonprod each invoke config with their own `env`, then pass the resulting values into the stack.
- `example_object_content` is deliberately env-specific — it demonstrates passing a value from the root module through the stack into a resource (the S3 object module).

When adding new shared resources, put them in `modules/stack/`. When a value must differ per environment, add a stack module variable and set it in each environment's `stack.tf`.

## Practices

You can run `tofu plan` locally to smoke test changes.

Pause and allow the user to review and commit changes when you are getting expected output from `tofu plan`.

Always run `tofu fmt -recursive` from `terraform/` so the stack module and environment roots are formatted.

## Provider versions

Each root pins one exact AWS provider version in its `versions.tf`, and commits its `.terraform.lock.hcl`, so local runs and the pipeline use the same provider. Both roots use the same version. The shared modules in `deps` only declare a range, such as `~> 6.0`.

To upgrade:

1. Change the version in both roots' `versions.tf`.
2. Regenerate both lock files, with checksums for the pipeline's platform and macOS:

   ```bash
   cd terraform/<root>
   rm -f .terraform.lock.hcl
   tofu init -backend=false -upgrade
   tofu providers lock -platform=linux_amd64 -platform=darwin_arm64
   ```

3. Commit both files, run the Check workflows, and expect `No changes`.

## External dependencies

A value that comes from outside a root, such as another repo's output or a resource managed in another environment, is an input variable in that root's `variables.tf`:

- Its `description` says where the value comes from and when it changes.
- Its `default` holds the current value, because the pipeline passes no `-var` flags.
- The root's `stack.tf` passes it to the stack.

A root that doesn't need the value doesn't declare it, and the stack's own default, usually `null` or `{}`, applies. Don't read another repo's or environment's state to get the value.

Nonprod's `parent_zone` is the example: prod's zone ID and name, which nonprod delegates its own zone from.

## Per-environment differences

Prod and nonprod run the same stack code. When an environment should create different resources, switch them with `count` or `for_each` on a value the root passes in, not with separate code:

```hcl
count = var.config.is_prod ? 1 : 0
```

A resource with `count` gets an index in its address, so read its outputs with `one(module.<name>[*].<output>)`, and when adding `count` to something that already exists, add a `moved` block to the `[0]` address so the existing environment plans a move, not a replacement.

## Dry-run examples

Some modules can't be applied for real here. `registered_domain` takes over a domain registered in the account, and a domain should be managed from exactly one place, which isn't this repo. Its example in `terraform/modules/stack/registered-domain.tf` exists to show the wiring and to catch interface changes, and it never creates anything:

- `count = var.registered_domain_dry_run ? 0 : 1`. Each root declares `registered_domain_dry_run` in `variables.tf`, default `true`, and passes it to the stack. The pipeline always uses the default, in prod and nonprod.
- With no instances, `tofu validate` and `tofu plan` still reject unknown or missing arguments, but may not check value types.
- The fuller check is a local plan with dry run off. Expect exactly one extra create, the takeover of `example.com`:

  ```bash
  cd terraform/prod
  tofu workspace select default
  tofu plan -var 'registered_domain_dry_run=false'
  ```

- **Never apply with dry run off**, locally or through Deploy. The example uses `example.com`, a reserved domain, so an accidental apply fails instead of taking over a real domain. Keep it that way.

## Environment lifecycle

This is an examples repo, not a long-lived staging environment. Treat the two environments differently:

**nonprod** — Ephemeral. Apply and destroy as needed to exercise examples. Do not assume resources persist between sessions. Use the **Deploy Infra nonprod** and **Destroy Infra nonprod** workflows for full cycles. It is fine (expected) for nonprod to have no resources most of the time.

**prod** — Maintained like production. Create resources and keep them through example code changes until cost or scope makes that impractical. Apply prod only from `main` after merge. The prod destroy workflow is intentionally stubbed; do not destroy prod casually.

Resource names keep the environments apart, since both may share one AWS account. Buckets append `env-suffix` from the config module (nonprod gets `-nonprod`; prod gets none). Hosted zones become a subdomain outside prod (`nonprod.<zone>`), and records take names relative to their zone, so they follow it.

Remote state is fully separated: prod and nonprod each define their own backend key in `main.tf`. Never share state between environments.

## CI workflow

All workflows are manual (`workflow_dispatch`). When triggering from the GitHub Actions UI, select the branch to run from — checkout uses that branch, not always `main`.

- **Feature branches:** Run **Check Infra nonprod** or **Check Infra prod** (plan only). This is the preferred smoke test. Plan is read-only and does not modify remote state.
- **After merge to `main`:** Run **Deploy Infra** workflows to apply changes.
- **nonprod teardown:** Run **Destroy Infra nonprod** when done with a test cycle.

Avoid running **Deploy** or **Destroy** from feature branches — those write to the same remote state as `main`.

## Migrating resources without replacement

When a change makes the provider plan to replace a resource whose real object doesn't need to change, re-adopt it instead of letting it be replaced:

1. Give the resource a new address, usually by renaming its module call. A `removed` block only accepts an address that's gone from the configuration.
2. Add a `removed` block for the old address, with `lifecycle { destroy = false }`.
3. Add an `import` block for the new address, with the real object's import ID.
4. Plan, and expect one forget and one import per resource, with no changes on the imported resource and nothing to add or destroy.

Put the blocks in the root whose state holds the old addresses, and only there. `terraform/prod/record-name-migration.tf` is the worked example, and the README explains why replacing a DNS record is worth avoiding.

## Working with deps

`deps` `main` is branch-protected, so every `deps` change lands through a pull request, with `tofu test` coverage. This repo picks changes up afterward on a branch, checked with the Check workflows before merging. A breaking `deps` change is smoke-tested first, from a throwaway branch here that points its `deps` sources at the `deps` branch with `?ref=<branch>`. `deps`' own `AGENTS.md` describes the workflow.

## Incubating new deps modules

A new `deps` module is built here first, because this repo can plan against real AWS and `deps` can't:

1. On a throwaway branch, build it as a local module at `terraform/modules/<name>/`, called with `source = "../<name>"`.
2. Run `tofu plan` locally, in the workspace the pipeline uses for that root, until the plan looks right. Add plan-only `tofu test` coverage with a mocked provider in the module's `tests/` folder.
3. Lift the module and its tests into `deps` `main`, and delete the branch.
4. Write a standard example here that uses the published module.

Rules that keep a spike safe:

- Run `tofu plan` only. Never run `tofu apply` on a spike branch, and never run Deploy or Destroy from one.
- A spike may plan against real resources that another repo manages, such as a real registered domain. That's the reason it must never be applied.
- Running `tofu test` in a local module folder writes a `.terraform.lock.hcl` there. Don't commit it: modules don't commit lock files.
