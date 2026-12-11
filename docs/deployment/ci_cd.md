# CI/CD

This file owns the GitHub Actions workflows: what each one runs and what triggers it. Local setup, the [`just`](https://github.com/casey/just) recipes and the pull request rules live in [`CONTRIBUTING.md`](../../CONTRIBUTING.md).

## Workflows

Workflows live in `.github/workflows`:

| Workflow | Trigger | What it does |
| --- | --- | --- |
| CI | Push to `main`, pull requests, `workflow_dispatch` | Three jobs on `ubuntu-26.04-arm`: `ci-package` installs the Python dependencies with [uv](https://docs.astral.sh/uv) on Python 3.15, then lints the palette renderer, audits the locked dependencies (`just audit-package`) and tests it through the `*-package` recipes; `ci-leaks` scans the full git history for leaked secrets with [betterleaks](https://github.com/betterleaks/betterleaks) (`just audit-leaks`); `ci-workflows` audits the workflows with [zizmor](https://github.com/zizmorcore/zizmor) |
| Deploy | Push to `main` touching `themes/**`, `workflow_dispatch` | Rebuilds theme.pivoshenko.dev |
