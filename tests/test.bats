#!/usr/bin/env bats

# Tests for the ddev-raise add-on.
# Run with:  bats tests
# Requires:  ddev, bats-core, docker.

setup() {
  set -eu -o pipefail
  export DIR="$( cd "$( dirname "$BATS_TEST_FILENAME" )" >/dev/null 2>&1 && pwd )/.."
  export PROJNAME="test-ddev-raise"
  export TESTDIR=$(mktemp -d)
  export DDEV_NONINTERACTIVE=true
  ddev delete -Oy "${PROJNAME}" >/dev/null 2>&1 || true
  cd "${TESTDIR}"
  ddev config --project-name="${PROJNAME}" --project-type=php
  ddev start -y >/dev/null
}

teardown() {
  set -eu -o pipefail
  ddev delete -Oy "${PROJNAME}" >/dev/null 2>&1 || true
  [ -n "${TESTDIR:-}" ] && rm -rf "${TESTDIR}"
}

health_checks() {
  # rai must be on PATH inside the web container...
  ddev exec "command -v rai"
  ddev exec "rai --version"
  # ...and reachable through the custom `ddev rai` command.
  ddev rai --version
}

@test "install from directory" {
  set -eu -o pipefail
  cd "${TESTDIR}"
  echo "# ddev add-on get ${DIR} with project ${PROJNAME} in $(pwd)" >&3
  ddev add-on get "${DIR}"
  ddev restart -y >/dev/null
  health_checks
}

@test "install from release" {
  set -eu -o pipefail
  # Opt-in only. This exercises `ddev add-on get <owner/repo>`, which requires the
  # add-on to be published as a GitHub release. It is NOT gated on GITHUB_REPOSITORY
  # because GitHub Actions always sets that, which would make the test run (and fail)
  # before any release exists. To enable once published, set in the workflow/env:
  #   RAISE_RELEASE_REPO=elabx/ddev-raise
  if [ -z "${RAISE_RELEASE_REPO:-}" ]; then
    skip "RAISE_RELEASE_REPO not set; skipping release install test (no published release yet)"
  fi
  cd "${TESTDIR}"
  echo "# ddev add-on get ${RAISE_RELEASE_REPO} with project ${PROJNAME} in $(pwd)" >&3
  ddev add-on get "${RAISE_RELEASE_REPO}"
  ddev restart -y >/dev/null
  health_checks
}
