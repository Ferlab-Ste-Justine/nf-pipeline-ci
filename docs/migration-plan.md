# Migration plan

How snv-post-processing, cnv-post-processing, quality-control-pipeline and seq-data-validation move
from their own copies of the CI to the shared workflows in this repo.

**Approach:** one pipeline at a time, one PR per pipeline. Each pipeline pins a released version of
this repo, so a later change here reaches a pipeline only when its pinned version is updated.

## Status

| Step | Ticket | Status |
| --- | --- | --- |
| 1. Release `v0.1.0` | BIOINFO-267 | In review (PR #2) |
| 2. Migrate cnv-post-processing | to create | Not started |
| 3. Migrate seq-data-validation | to create | Not started |
| 4. Migrate snv-post-processing | to create | Not started |
| 5. Migrate quality-control-pipeline | to create | Not started |
| 6. Release `v1.0.0` and turn on Dependabot | to create | Not started |

Why this order:

1. **cnv-post-processing**: its lint and its full test suite already pass through the shared
   workflows.
2. **seq-data-validation**: the smallest and fastest suite.
3. **snv-post-processing**: the largest suite, and recently active. Better once the process is proven.
4. **quality-control-pipeline**: its nf-core lint already fails today. The fix is in
   [nf-core/tools#4492](https://github.com/nf-core/tools/pull/4492) and needs an nf-core release.

## Step 1: release `v0.1.0`

1. Merge PR #2.
2. Tag `v0.1.0` on `main`.
3. Ask DevOps for the two changes listed under "Requests to DevOps".

## Steps 2 to 5: migrate a pipeline

### Changes in the pipeline's PR

| File | Change |
| --- | --- |
| `.github/workflows/linting.yml` | Calls the shared `linting.yml`. Keeps its triggers. |
| `.github/workflows/nf-test.yml` | Calls the shared `nf-test.yml`. Keeps its triggers and `concurrency`. |
| `.github/workflows/ci-full-run.yml` | Stays in the pipeline. Only its S3 download step changes, to the shared `copy-test-data`. |
| `.github/actions/` | Delete `copy-test-data`, `get-shards` and `nf-test`. |
| `.nf-core.yml` | Add the three lint exceptions, because nf-core expects the deleted files. |
| `nf-test.config` | Remove `.github/actions/nf-test/action.yml` from `triggers`. Keep `.github/workflows/nf-test.yml`. |

The caller files and the lint exceptions are in the README, under
["Using a shared piece"](../README.md#using-a-shared-piece), ready to copy.

The S3 path of the test dataset used to be a default in the local `copy-test-data`. It is now written
in both `nf-test.yml` and `ci-full-run.yml`, so a new dataset version must be changed in both:

| Pipeline | Current dataset |
| --- | --- |
| cnv-post-processing | `s3://ferlab-public-dataset/nextflow/cnv-post-processing/V2/data-test` |
| seq-data-validation | `s3://ferlab-public-dataset/nextflow/seq-data-validation/V1/data-test` |
| snv-post-processing | `s3://ferlab-public-dataset/nextflow/snv-post-processing/V8/data-test` |
| quality-control-pipeline | `s3://ferlab-public-dataset/nextflow/quality-control-pipeline/V1/data-test` |

### Before merging

- [ ] The full suite ran, not just a few tests. It starts by itself, because `nf-test.yml` is one of
      the pipeline's `triggers`.
- [ ] The number of tests is the same as before the migration.
- [ ] Tests pass on Nextflow 24.10.5 and 25.10.4.
- [ ] Both lint jobs pass (for quality-control-pipeline, no new lint error).
- [ ] `ci-full-run.yml` passes.

### After merging

- Ask DevOps to require `nf-test / confirm-pass` on the pipeline.
- Watch a few normal PRs before starting the next pipeline.

Check names change: `confirm-pass` becomes `nf-test / confirm-pass`, for example. This blocks no PR,
because no pipeline requires these checks today.

### If something goes wrong

Revert the pipeline's PR: its own workflows and actions come back as they were. If
`nf-test / confirm-pass` is already required, ask DevOps to remove that requirement first, or every PR
will wait for a check that no longer exists.

## Updating the version before `v1.0.0`

Fixes are released here as `v0.1.1`, `v0.1.2` and so on. Update a pipeline by hand, only if it needs
the fix: change the SHA and the version comment wherever the pipeline calls this repo. Changing
`nf-test.yml` runs the full suite, so the PR tests the new version.

## Step 6: release `v1.0.0` and turn on Dependabot

When all four pipelines have migrated and about a month has passed without an urgent fix:

1. Tag `v1.0.0`.
2. Ask DevOps to add the Dependabot secrets to the four pipelines.
3. Add a `dependabot.yml` to each pipeline, limited to updates of this repo.

Why not earlier: each early fix would open a PR in every migrated pipeline, and each PR needs an
approval.

This repo already has its own `dependabot.yml`, and keeps it. It does not affect the pipelines.

## Requests to DevOps

| When | Where | Request |
| --- | --- | --- |
| After PR #2 is merged | nf-pipeline-ci | Make `confirm-pass` a required check on `main`. |
| After PR #2 is merged | nf-pipeline-ci | Add the two S3 secrets as Dependabot secrets. |
| After each migration | The migrated pipeline | Make `nf-test / confirm-pass` a required check on `main`. |
| Before step 6 | The four pipelines | Add the two S3 secrets as Dependabot secrets. |

The two secrets are `FERLAB_PUBLIC_DATASET_READ_AWS_ACCESS_KEY_ID` and
`FERLAB_PUBLIC_DATASET_READ_AWS_SECRET_ACCESS_KEY`. They already exist as Actions secrets, but GitHub
does not give Actions secrets to runs started by Dependabot, so the tests of its PRs would fail at the
S3 download.

## Not part of the migration

- **Most tests fail on the newest Nextflow version** (`latest-everything`) in the four pipelines'
  current CI. These jobs show green today and still will, but with a warning. Fixing the pipelines is
  separate work.
