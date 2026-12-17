# nf-pipeline-ci

Reusable GitHub Actions workflows (`workflow_call`) and composite actions shared by the Ferlab Nextflow pipelines:

- [snv-post-processing](https://github.com/Ferlab-Ste-Justine/snv-post-processing)
- [cnv-post-processing](https://github.com/Ferlab-Ste-Justine/cnv-post-processing)
- [quality-control-pipeline](https://github.com/Ferlab-Ste-Justine/quality-control-pipeline)
- [seq-data-validation](https://github.com/Ferlab-Ste-Justine/seq-data-validation)

This repo holds only CI plumbing. Tests (`*.nf.test`, snapshots, fixtures), `nf-test.config` and
`conf/test*.config` stay in each pipeline repo.

## Contents

| Path | Kind | Purpose |
| --- | --- | --- |
| `.github/workflows/actionlint.yml` | Internal | Lints this repo's workflows and actions on every PR. Required check on `main`. |
| `.github/workflows/self-test.yml` | Internal | Runs the shared workflows and actions from the PR on real pipelines, and checks that bad inputs fail. Its `confirm-pass` job is meant to become a required check. |
| `.github/workflows/linting.yml` | Reusable workflow | pre-commit and `nf-core pipelines lint`. |
| `.github/workflows/nf-test.yml` | Reusable workflow | The pipeline's nf-test suite, sharded, on several Nextflow versions. |
| `actions/copy-test-data` | Composite action | Downloads a pipeline's test dataset from S3 into `data-test/`. |
| `actions/nf-core-lint`, `actions/get-shards`, `actions/nf-test` | Composite actions | Building blocks of the two reusable workflows. Pipelines call the workflows, not these. |

No pipeline uses these pieces yet. They migrate one at a time: see the
[migration plan](docs/migration-plan.md).

## How it fits together

### Who calls what

Once a pipeline has migrated, its two workflow files only call the shared ones:

```text
 PIPELINE REPO                            NF-PIPELINE-CI (this repo)
 keeps its triggers, tests,
 snapshots and configs                    workflows              actions

 .github/workflows/
 ├── linting.yml ───────── calls ───────> linting.yml
 │                                        ├── pre-commit
 │                                        └── nf-core ─────────> nf-core-lint
 │
 └── nf-test.yml ───────── calls ───────> nf-test.yml
                                          ├── nf-test-changes ─> get-shards
                                          ├── nf-test ─────────> copy-test-data
                                          │                └───> nf-test
                                          └── confirm-pass
```

`nf-test` names both a workflow and an action: the workflow (`.github/workflows/nf-test.yml`)
organizes the jobs, and the action (`actions/nf-test`) runs the tests inside one job.

### Inside `nf-test.yml`

```text
 ┌──────────────────────────────────────────────────────────┐
 │ JOB nf-test-changes                                      │
 │   get-shards: which tests does the PR affect?            │
 │               how many parallel jobs (shards)?           │
 └────────────┬────────────────────────────────┬────────────┘
              │ 1 shard or more                │ 0 shards
              v                                │ (nothing to test)
 ┌─────────────────────────────────────────┐   │
 │ JOB nf-test                             │   │
 │ one per shard x Nextflow version        │   │
 │         x profile (6 at most by default)│   │
 │                                         │   │
 │   1. copy-test-data  (S3 -> data-test/) │   │
 │   2. disk cleanup    (only if < 50 GB)  │   │
 │   3. nf-test                            │   │
 │      ├── install Nextflow and nf-test   │   │
 │      ├── fetch-plugins.sh (retries)     │   │
 │      ├── run the tests                  │   │
 │      └── write the results table        │   │
 │   4. warn if latest-everything failed   │   │
 └────────────┬────────────────────────────┘   │
              v                                v
 ┌──────────────────────────────────────────────────────────┐
 │ JOB confirm-pass: one overall result, green or red       │
 └──────────────────────────────────────────────────────────┘
```

### How this repo tests itself

On every PR here:

```text
 actionlint.yml ────────────> lints the workflows

 self-test.yml
 ├── copy-test-data ────────> a real dataset, plus two bad paths that must fail
 ├── linting ───────────────> linting.yml on cnv-post-processing
 ├── nf-core-lint-failures ─> two broken pipelines that must fail
 ├── nf-test ───────────────> nf-test.yml on a few seq-data-validation tests
 ├── get-shards-failures ───> a path without tests, which must fail
 ├── nf-test-failures ──────> broken tests that must fail
 │
 └── confirm-pass <── waits for all six
```

## Inputs

### `actions/copy-test-data` (composite action)

| Input | Required | Default | Description |
| --- | --- | --- | --- |
| `s3_path` | yes | | S3 prefix of the test dataset, e.g. `s3://ferlab-public-dataset/nextflow/<pipeline>/<version>/data-test`. Must start with `s3://`. |
| `destination` | no | `data-test` | Local directory to copy into. |
| `aws_access_key_id` | yes | | Key with read access to the bucket. |
| `aws_secret_access_key` | yes | | Secret for that key. |
| `aws_region` | no | `ca-central-1` | Region of the bucket. |

Output: `file_count`, the number of files in `destination` after the copy.

Fails when `s3_path` does not start with `s3://`, when the AWS CLI is missing, or when nothing was
copied (`aws s3 cp --recursive` succeeds silently on a mistyped prefix).

Secrets: callers pass `FERLAB_PUBLIC_DATASET_READ_AWS_ACCESS_KEY_ID` and
`FERLAB_PUBLIC_DATASET_READ_AWS_SECRET_ACCESS_KEY`, set per repo.

### `.github/workflows/linting.yml` (reusable workflow)

| Input | Type | Required | Default | Description |
| --- | --- | --- | --- | --- |
| `nextflow_version` | string | no | `24.10.5` | Nextflow version used by nf-core lint. |
| `pipeline_repository`, `pipeline_ref` | string | no | the caller | Pipeline and commit to lint. For this repo's self-test; pipelines leave them empty. |

Secrets: none. Jobs: `pre-commit`, `nf-core`.

The nf-core version comes from `nf_core_version` in the pipeline's `.nf-core.yml`. PRs to `main` or
`master` also get the `--release` checks. The lint logs are uploaded as the `linting-logs` artifact.

### `.github/workflows/nf-test.yml` (reusable workflow)

| Input | Type | Required | Default | Description |
| --- | --- | --- | --- | --- |
| `test_data_s3_path` | string | yes | | S3 prefix of the test dataset, copied to `data-test/`. |
| `run_all` | boolean | no | `false` | Run the full suite instead of only the tests affected since `HEAD^`. Always on for releases. |
| `paths` | string | no | all tests | Run only these test files or directories, separated by spaces. Implies `run_all` for them. |
| `nxf_versions` | string | no | `["24.10.5", "25.10.4", "latest-everything"]` | JSON array of Nextflow versions. Include the pipeline's minimum version. |
| `profiles` | string | no | `["docker"]` | JSON array of profiles. Only docker-based ones are set up. |
| `max_shards` | number | no | `2` | Maximum number of shards per version and profile. |
| `nft_version` | string | no | `0.9.2` | nf-test version. |
| `timeout_minutes` | number | no | `90` | Time limit of each test job. |
| `min_free_disk_gb` | number | no | `50` | Clean up the runner's disk (2-4 minutes) only when less than this is free. |
| `pipeline_repository`, `pipeline_ref` | string | no | the caller | Pipeline and commit to test. For this repo's self-test; pipelines leave them empty. |

Secrets: `FERLAB_PUBLIC_DATASET_READ_AWS_ACCESS_KEY_ID` and
`FERLAB_PUBLIC_DATASET_READ_AWS_SECRET_ACCESS_KEY`, both required. Callers pass them with
`secrets: inherit`.

The check to require is `<caller job> / confirm-pass`. It passes when every test passed, or when the
PR affects no test.

**A failing `latest-everything` leg stays green.** It only adds a warning to the run page, so read the
warnings before relying on it.

<!--
Template for each shared piece:

### `.github/workflows/<name>.yml` (reusable workflow)

| Input | Type | Required | Default | Description |
| --- | --- | --- | --- | --- |

Secrets: list them, or "none". Callers pass secrets with `secrets: inherit`.
-->

## Using a shared piece

Callers pin by full commit SHA, with the release tag in a comment, so Dependabot can update them later.

A composite action is a step:

```yaml
steps:
  - uses: Ferlab-Ste-Justine/nf-pipeline-ci/actions/copy-test-data@<sha> # v0.1.0
    with:
      s3_path: s3://ferlab-public-dataset/nextflow/<pipeline>/<version>/data-test
      aws_access_key_id: ${{ secrets.FERLAB_PUBLIC_DATASET_READ_AWS_ACCESS_KEY_ID }}
      aws_secret_access_key: ${{ secrets.FERLAB_PUBLIC_DATASET_READ_AWS_SECRET_ACCESS_KEY }}
```

A reusable workflow is a job. The triggers and `concurrency` stay in the pipeline. Its
`.github/workflows/nf-test.yml` becomes:

```yaml
name: Run nf-test
on:
  pull_request:
  release:
    types: [published]
  workflow_dispatch:
    inputs:
      run_all:
        description: "Run the full test suite"
        type: boolean
        default: true

concurrency:
  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.ref }}
  cancel-in-progress: true

permissions:
  contents: read

jobs:
  nf-test:
    uses: Ferlab-Ste-Justine/nf-pipeline-ci/.github/workflows/nf-test.yml@<sha> # v0.1.0
    with:
      test_data_s3_path: s3://ferlab-public-dataset/nextflow/<pipeline>/<version>/data-test
      run_all: ${{ inputs.run_all == true }}
    secrets: inherit
```

`linting.yml` is the same idea, without inputs or secrets:

```yaml
jobs:
  lint:
    uses: Ferlab-Ste-Justine/nf-pipeline-ci/.github/workflows/linting.yml@<sha> # v0.1.0
```

nf-core lint expects the files this replaces. Once the pipeline calls the shared `nf-test.yml` and its
local actions are deleted, add this to its `.nf-core.yml`:

```yaml
lint:
  actions_nf_test: false # the version matrix is in nf-pipeline-ci
  files_exist:
    - .github/actions/get-shards/action.yml
    - .github/actions/nf-test/action.yml
```

Callers update the pinned version by hand until this repo reaches `v1.0.0`. After that, they add a
`dependabot.yml` with `package-ecosystem: github-actions`, limited to this repo.

## Versioning

- Releases are SemVer tags (`vX.Y.Z`) on `main`.
- **Major**: an input removed or renamed, a default changed in a way that alters results, or a new
  required secret. **Minor**: a new optional input or a new shared piece. **Patch**: fixes only.
- Never move or delete a published tag; callers pin its SHA.
- Release notes list every input change and what callers must do.

## Contributing

- Open a PR against `main`. One approval from `@Ferlab-Ste-Justine/bioinfo-devs-1` is required.
- Branch protection, required checks, secrets and org Actions policy are managed by DevOps.
- Rules for workflows that are, or may become, required checks:
  - Never rename a required job. GitHub keeps waiting for the old name and blocks every PR.
  - No `paths:` filter. A skipped workflow never reports, so the PR stays blocked.
  - For matrix jobs, require one aggregator job, not each combination.
- Pin every third-party action by full commit SHA, with its tag in a comment.
- The repo must stay public: public pipelines cannot call reusable workflows in a private repo.
