#!/usr/bin/env bash
#
# Guards the commit subjects the automation workflows generate.
#
# `commitlint.config.js` rejects sentence-case, start-case, pascal-case and
# upper-case subjects. A workflow's `commit-message:` becomes a commit on the
# pull request it opens, so a capitalised subject there fails the `commitlint`
# check on a pull request no human wrote - which is how the scheduled pnpm audit
# run failed with "subject must not be sentence-case".
#
# Unlike Dependabot's commits, these subjects are ours to word, so the fix is to
# write them in lower case rather than to relax the rule.
#
# The check is a proxy for `subject-case`: it only rejects a subject that starts
# with a capital, which is the shape that actually occurred. It does not reimplement
# commitlint's four case tests, so it will not catch a pascal-case word later in an
# otherwise lower-case subject.
set -uo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
workflows_dir="${repo_root}/.github/workflows"

# Files the workflow-template sync owns: it copies these from nextcloud/.github
# and would revert an edit here. Their subjects have to be fixed upstream, so
# they are not this repository's to assert.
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

checked=0
for workflow in "${workflows_dir}"/*.yml; do
    name="$(basename "${workflow}")"
    is_template_managed "${name}" && continue

    # The value is single-quoted and may contain `${{ }}`, so strip the quotes
    # rather than trying to parse YAML.
    while IFS= read -r line; do
        message="${line#*commit-message:}"
        message="${message#"${message%%[![:space:]]*}"}"
        message="${message%\'}"
        message="${message#\'}"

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
