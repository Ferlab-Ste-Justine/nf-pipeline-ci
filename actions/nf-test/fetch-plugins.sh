#!/usr/bin/env bash
# Download the plugins listed in nf-test.config, with retries.
# nf-test fetches them from GitHub on first use and gives up on the first HTTP error, which
# failed the cnv-post-processing v2.0.0 release run. `nf-test list` loads them without running
# any test; they stay in .nf-test/plugins for the rest of the job.
set -euo pipefail

log=$(mktemp)
for wait in 10 30 60 0; do
  if nf-test list >"$log" 2>&1; then
    grep '^Load ' "$log" || echo "No nf-test plugin to load"
    exit 0
  fi
  tail -5 "$log"
  if [[ "$wait" -gt 0 ]]; then
    echo "::warning::nf-test could not load its config or plugins, retrying in ${wait}s"
    sleep "$wait"
  fi
done
echo "::error::nf-test could not load its config or plugins after 4 attempts"
exit 1
