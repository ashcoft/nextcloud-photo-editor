const coreRules = require('@commitlint/rules').default
/*
 * The bot updaters generate start-case subjects: Dependabot's `chore(deps)` and
 * `chore(actions)` commits, and the nextcloud/ocp workflow's `chore(dev-deps)`
 * commit. Dependabot's header also carries both full SHAs and runs past 100
 * characters. None can be reworded from here, so `subject-case` and
 * `header-max-length` are relaxed for those commits only; every other rule still
 * applies, so a bump commit malformed in any other way is still rejected.
 */
const BOT_COMMIT = /^chore\((deps|dev-deps|actions)\): Bump /;

const relaxedForBots = (rule) => (parsed, when, value) =>
  BOT_COMMIT.test(parsed.header || '') ? [true] : rule(parsed, when, value);

module.exports = {
  extends: ['@commitlint/config-conventional'],
  plugins: [
    {
      rules: {
        'subject-case': relaxedForBots(coreRules['subject-case']),
        'header-max-length': relaxedForBots(coreRules['header-max-length']),
      },
    },
  ],
  rules: {
    'type-enum': [2, 'always', [
      'feat',
      'fix',
      'docs',
      'style',
      'refactor',
      'perf',
      'test',
      'chore',
      'ci',
      'build',
      'revert'
    ]],
    'subject-case': [2, 'never', ['sentence-case', 'start-case', 'pascal-case', 'upper-case']],
    'header-max-length': [2, 'always', 100]
  }
};
