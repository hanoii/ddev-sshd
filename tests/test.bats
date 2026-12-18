
# Bats is a testing framework for Bash
# Documentation https://bats-core.readthedocs.io/en/stable/
#!/usr/bin/env bats
# Bats libraries documentation https://github.com/ztombol/bats-docs

# For local tests, install bats-core, bats-assert, bats-file, bats-support
# And run this in the add-on root directory:
#   bats ./tests/test.bats
# To exclude release tests:
#   bats ./tests/test.bats --filter-tags '!release'
# For debugging:
#   bats ./tests/test.bats --show-output-of-passing-tests --verbose-run --print-output-on-failure

setup() {
  set -eu -o pipefail

  # Override this variable for your add-on:
  export GITHUB_REPO=hanoii/ddev-sshd

  export TEST_BREW_PREFIX="$(brew --prefix 2>/dev/null || true)"
  export BATS_LIB_PATH="${BATS_LIB_PATH}:${TEST_BREW_PREFIX}/lib:/usr/lib/bats"
  bats_load_library bats-assert
  bats_load_library bats-file
  bats_load_library bats-support

  export DIR="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." >/dev/null 2>&1 && pwd)"
  export PROJNAME="test-$(basename "${GITHUB_REPO}")"
  mkdir -p "${HOME}/tmp"
  export TESTDIR="$(mktemp -d "${HOME}/tmp/${PROJNAME}.XXXXXX")"
  export DDEV_NONINTERACTIVE=true
  export DDEV_NO_INSTRUMENTATION=true
  ddev delete -Oy "${PROJNAME}" >/dev/null 2>&1 || true
  cd "${TESTDIR}"
  run ddev config --project-name="${PROJNAME}" --project-tld=ddev.site \
    --web-environment-add=DDEV_SSHD_TEST_SECRET=not-in-ssh-config
  assert_success
  run ddev start -y
  assert_success
}

health_checks() {
  # Do something useful here that verifies the add-on
  ddev exec "echo | curl -s telnet://localhost:22" | grep SSH
  sshd_config_checks
  ssh_checks

  # ddev start on a running project must leave sshd running (ddev/ddev#9233)
  run ddev start -y
  assert_success
  ddev exec "echo | curl -s telnet://localhost:22" | grep SSH
}

sshd_config_checks() {
  local port
  port=$(docker port "ddev-${PROJNAME}-web" 22 | head -n1)
  port=${port##*:}
  run ddev sshd:config --dry-run
  assert_success
  refute_output --partial "error"
  assert_line "Host ${PROJNAME}.ddev.site"
  assert_line "  Port ${port}"
  refute_output --partial "SetEnv"
}

# The full flow, without touching the host's own ~/.ssh or ssh agent: a
# throwaway key authorized through sshd:keys, the ssh config written for real
# under a HOME of the test's own, and an ssh connection made with them.
ssh_checks() {
  local key="${TESTDIR}/id_ed25519" # the project root, /var/www/html inside
  local home="${TESTDIR}/home"

  # sshd:keys reads the keys from an agent of the test's own rather than the
  # shared ddev-ssh-agent. It runs on every 'ddev start', so it runs twice.
  ssh-keygen -q -t ed25519 -N "" -C ddev-sshd-test -f "${key}"
  run ddev exec '
    eval "$(ssh-agent -s)" >/dev/null
    ssh-add -q - < /var/www/html/id_ed25519
    bash /mnt/ddev_config/commands/web/sshd:keys && bash /mnt/ddev_config/commands/web/sshd:keys
    status=$?
    ssh-agent -k >/dev/null
    exit $status'
  assert_success
  run ddev exec 'stat -c %a ~/.ssh/authorized_keys; grep -c ddev-sshd-test ~/.ssh/authorized_keys'
  assert_line --index 0 "600"
  assert_line --index 1 "1"

  # Run directly with the variables ddev gives it, since 'ddev sshd:config'
  # would write to the real HOME. Twice, with a config already there.
  mkdir -p "${home}/.ssh"
  printf 'Host example\n  User example\n' > "${home}/.ssh/config"
  local sshd_config=(env HOME="${home}"
    DDEV_SITENAME="${PROJNAME}" DDEV_PROJECT="${PROJNAME}" DDEV_HOSTNAME="${PROJNAME}.ddev.site"
    bash "${TESTDIR}/.ddev/commands/host/sshd:config")
  run "${sshd_config[@]}"
  assert_success
  assert_output --partial 'Added Include "config.ddev.d/*" at the top of ~/.ssh/config'
  assert_output --partial "Wrote ~/.ssh/config.ddev.d/${PROJNAME}: ssh ${PROJNAME}.ddev.site"
  run "${sshd_config[@]}"
  assert_success
  refute_output --partial "Added Include"
  assert_output --partial "~/.ssh/config.ddev.d/${PROJNAME} is up to date"
  run grep -cxF 'Include "config.ddev.d/*"' "${home}/.ssh/config"
  assert_output "1"
  run grep -xF 'Host example' "${home}/.ssh/config"
  assert_success
  assert_file_exists "${home}/.ssh/config.ddev.d/${PROJNAME}"

  run env -u SSH_AUTH_SOCK ssh -F "${home}/.ssh/config.ddev.d/${PROJNAME}" \
    -i "${key}" -o IdentitiesOnly=yes -o BatchMode=yes -o RequestTTY=no -o LogLevel=ERROR \
    "${PROJNAME}.ddev.site" 'echo "${DDEV_PROJECT}:$(pwd):${DDEV_SSHD_TEST_SECRET}"'
  assert_success
  assert_output "${PROJNAME}:/var/www/html:not-in-ssh-config"
  run grep -F "not-in-ssh-config" "${home}/.ssh/config.ddev.d/${PROJNAME}"
  assert_failure
}

teardown() {
  set -eu -o pipefail
  ddev delete -Oy "${PROJNAME}" >/dev/null 2>&1
  # Persist TESTDIR if running inside GitHub Actions. Useful for uploading test result artifacts
  # See example at https://github.com/ddev/github-action-add-on-test#preserving-artifacts
  if [ -n "${GITHUB_ENV:-}" ]; then
    [ -e "${GITHUB_ENV:-}" ] && echo "TESTDIR=${HOME}/tmp/${PROJNAME}" >> "${GITHUB_ENV}"
  else
    [ "${TESTDIR}" != "" ] && rm -rf "${TESTDIR}"
  fi
}

@test "install from directory" {
  set -eu -o pipefail
  echo "# ddev add-on get ${DIR} with project ${PROJNAME} in $(pwd)" >&3
  run ddev add-on get "${DIR}"
  assert_success
  run ddev restart -y
  assert_success
  health_checks
}

# bats test_tags=release
@test "install from release" {
  set -eu -o pipefail
  echo "# ddev add-on get ${GITHUB_REPO} with project ${PROJNAME} in $(pwd)" >&3
  run ddev add-on get "${GITHUB_REPO}"
  assert_success
  run ddev restart -y
  assert_success
  health_checks
}
