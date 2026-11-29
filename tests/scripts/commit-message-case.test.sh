#!/usr/bin/env bash
#
# Guards the commit subjects the automation workflows generate.
#
# `commitlint.config.js` rejects sentence-case subjects, and a workflow's
# `commit-message:` becomes a commit on the pull request it opens, so a
# capitalised subject there fails `commitlint` on a pull request no human wrote.
# `create-pull-request` derives the commit subject from the pull request title
# when no `commit-message:` is given, so every workflow that opens a pull request
# has to state one.
#
# The case check is a proxy for `subject-case`: it only rejects a subject that
# starts with a capital, which is the shape that occurred. It does not reimplement
# commitlint's four case tests, so it will not catch a pascal-case word later in an
# otherwise lower-case subject.
set -uo pipefail
shopt -s nullglob

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
workflows_dir="${repo_root}/.github/workflows"

# Files the workflow-template sync owns: it copies these from nextcloud/.github
# and would revert an edit here, so their subjects are not this repository's to
# assert.
template_managed="update-nextcloud-ocp.yml sync-workflow-templates.yml"

failures=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; failures=$((failures + 1)); }

is_template_managed() {
    local name="$1" managed
    for managed in ${template_managed}; do
        [[ "${name}" == "${managed}" ]] && return 0
    done
    return 1
}

# unquote <value> strips one layer of single or double quotes, whichever the
# value is wrapped in.
unquote() {
    case "$1" in
        \'*\' | \"*\") printf '%s' "${1:1:${#1}-2}" ;;
        *) printf '%s' "$1" ;;
    esac
}

checked=0
for workflow in "${workflows_dir}"/*.yml "${workflows_dir}"/*.yaml; do
    name="$(basename "${workflow}")"
    is_template_managed "${name}" && continue

    if grep -q 'peter-evans/create-pull-request' "${workflow}" &&
        ! grep -qE '^[[:space:]]*commit-message:' "${workflow}"; then
        fail "${name}: opens a pull request without a commit-message, so the subject falls back to the title"
    fi

    while IFS= read -r line; do
        message="${line#*commit-message:}"
        message="${message#"${message%%[![:space:]]*}"}"
        message="$(unquote "${message}")"

        # `type(scope)!: subject` -> subject.
        subject="${message#*: }"
        if [[ "${subject}" == "${message}" ]]; then
            fail "${name}: '${message}' is not a conventional commit header"
            continue
        fi

        checked=$((checked + 1))
        if [[ "${subject}" =~ ^[A-Z] ]]; then
            fail "${name}: subject '${subject}' starts with a capital, which commitlint rejects as sentence-case"
        else
            pass "${name}: '${message}'"
        fi
    done < <(grep -E '^[[:space:]]*commit-message:' "${workflow}")
done

if [[ "${checked}" -eq 0 ]]; then
    fail "no commit-message found in ${workflows_dir}; the check would be vacuous"
fi

echo
if [[ "${failures}" -eq 0 ]]; then
    echo "All commit-message case tests passed."
else
    echo "${failures} test(s) failed."
fi
exit "${failures}"
