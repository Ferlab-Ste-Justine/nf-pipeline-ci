# CLAUDE.md

Shared CI for the Ferlab Nextflow pipelines (snv-post-processing, cnv-post-processing,
quality-control-pipeline, seq-data-validation): reusable workflows (`on: workflow_call`) and composite actions only.
Tests, snapshots, fixtures, `nf-test.config` and `conf/test*.config` stay in each pipeline repo.

Roadmap and task list: "Pipeline fleet testing roadmap" doc,
https://claude.ai/artifact/WuYXHiyjSVzpx4S3pKDTLU

## Commits and branches

- Commit title format: `<type>: BIOINFO-<n> <summary>`, imperative, lowercase after the ticket.
  Example: `git commit -m "docs: BIOINFO-267 note that gh is installed in the devcontainer"`
- `<type>` is a Conventional Commits type: `chore`, `ci`, `feat`, `fix`, `docs`, `refactor`, `test`.
- Tickets are `BIOINFO-<n>`. Take the number from the branch name (`feat/BIOINFO-267-dev` →
  BIOINFO-267); if the branch has none, ask the user. Older commits use OPSSUP-148; don't reuse it.
- Branch name: `<type>/BIOINFO-<n>-<short-desc>`.
- Never commit to `main`; branch first, open a PR. One PR per task.

## Rules for workflows and actions

- Pin every third-party action by full commit SHA with its tag in a comment:
  `uses: actions/checkout@<sha> # v7.0.1`. Get the SHA with
  `git ls-remote https://github.com/<owner>/<repo> 'refs/tags/<tag>*'` (use the `^{}` line if present).
- Binaries downloaded in a workflow are pinned by version and verified with `sha256sum --check`.
- Default to `permissions: contents: read` and `persist-credentials: false` on checkout.
- Every shared action or workflow gets a job in `.github/workflows/self-test.yml` that uses it
  from the PR (`./actions/...`), with real data and at least one input that must fail; add the
  job to `confirm-pass`'s `needs`. A job that calls a reusable workflow cannot be marked as
  expected to fail, so put its logic in a composite action and test the bad input there.
- Inside a reusable workflow, `uses: ./...` resolves in the caller's checkout. To use this repo's
  actions, check it out at `job.workflow_sha` into `.nf-pipeline-ci` first (see `nf-test.yml`).
- Required checks (`actionlint`; `confirm-pass` from `self-test.yml` once DevOps adds it):
  - never rename a required job: GitHub waits for the old name and blocks every PR;
  - no `paths:` filter on a required workflow: a skipped workflow never reports;
  - for matrices, require one aggregator job, not each combination.
- The repo must stay public: public pipelines cannot call reusable workflows in a private repo.
- Versioning is SemVer tags on `main`; never move a published tag. See README "Versioning".
- Document every input and secret of a shared piece in the README "Inputs" section.

## Checking changes

Lint locally before committing (same pinned version as CI):

```bash
actionlint -color   # from the repo root; install shellcheck too so run: blocks are checked
```

## Ownership

- Bioinfo (`@Ferlab-Ste-Justine/bioinfo-devs-1`, maintain): workflows, actions, CODEOWNERS,
  dependabot.yml, tests. Changes go through PR.
- DevOps (admin): branch protection, required status checks, org Actions policy, teams, secrets.
  Changes there are requests to DevOps, not something to do from this repo.

## Environment

- `gh` is installed in the devcontainer (`github-cli` feature). Its login lives in the
  `nf-dev-gh-config` volume and survives rebuilds; if `gh auth status` shows no login, ask the
  user to run `gh auth login` once.
