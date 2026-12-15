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
| `.github/workflows/self-test.yml` | Internal | Runs the shared actions from the PR against real test data and bad inputs. Its `confirm-pass` job is meant to become a required check. |
| `actions/copy-test-data` | Composite action | Downloads a pipeline's test dataset from S3 into `data-test/`. |

Shared workflows and actions are added here as they are migrated out of the pipelines
(`copy-test-data` → `linting.yml` → `nf-test.yml`). Each one documents its inputs below.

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

<!--
Template for each shared piece:

### `.github/workflows/<name>.yml` (reusable workflow)

| Input | Type | Required | Default | Description |
| --- | --- | --- | --- | --- |

Secrets: list them, or "none". Callers pass secrets with `secrets: inherit`.
-->

## Using a shared piece

Callers pin by full commit SHA, with the release tag in a comment, so Dependabot can open bump PRs.

A composite action is a step:

```yaml
steps:
  - uses: Ferlab-Ste-Justine/nf-pipeline-ci/actions/copy-test-data@<sha> # v0.1.0
    with:
      s3_path: s3://ferlab-public-dataset/nextflow/<pipeline>/<version>/data-test
      aws_access_key_id: ${{ secrets.FERLAB_PUBLIC_DATASET_READ_AWS_ACCESS_KEY_ID }}
      aws_secret_access_key: ${{ secrets.FERLAB_PUBLIC_DATASET_READ_AWS_SECRET_ACCESS_KEY }}
```

A reusable workflow is a job:

```yaml
jobs:
  nf-test:
    uses: Ferlab-Ste-Justine/nf-pipeline-ci/.github/workflows/nf-test.yml@<sha> # v1.2.0
    with:
      test_data_s3_path: s3://ferlab-public-dataset/nextflow/<pipeline>/<version>/data-test
    secrets: inherit
```

The caller repo needs `package-ecosystem: github-actions` in its `dependabot.yml`.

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
