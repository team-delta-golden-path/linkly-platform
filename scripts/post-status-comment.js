// Posts one status comment: what passed, what failed and what to do next.
const { isLatestCommit, upsertComment } = require('./comment-helpers');

module.exports = async ({ github, context, core }) => {
  if (!(await isLatestCommit({ github, context, core }))) return;

  const sha = context.payload.pull_request.head.sha;
  const marker = '<!-- terraform-pr-status -->';

  const nextAction = {
    'Terraform fmt': 'Run `terraform fmt -recursive` and push.',
    'Terraform validate': 'Fix the error in the log. This is a code problem, so retrying will not help.',
    'TFLint': 'Fix the finding, or disable the rule in `.tflint.hcl` with a reason.',
    'Checkov': 'Fix the finding, or add it to `skip-check` in `.checkov.yml` with a reason and an approver. Retrying will not help.',
  };
  const checks = [
    ['Terraform fmt', process.env.FMT],
    ['Terraform validate', process.env.VALIDATE],
    ['TFLint', process.env.TFLINT],
    ['Checkov', process.env.CHECKOV],
  ];
  const notRun = r => r === 'skipped' || r === '';
  const label = r => r === 'success' ? 'passed' : (notRun(r) ? 'did not run' : 'FAILED');

  const rows = checks.map(([name, r]) => `| ${name} | ${label(r)} |`);
  const plan = process.env.PLAN_JOB;
  const planText = plan === 'success' ? 'passed'
    : plan === 'skipped' ? 'not run (AWS_PLAN_ROLE_ARN is not set)'
    : 'FAILED';
  rows.push(`| Terraform plan (dev and prod) | ${planText} |`);

  const todo = [];
  for (const [name, r] of checks) {
    if (r !== 'success' && !notRun(r)) todo.push(`- **${name}:** ${nextAction[name]}`);
  }
  if (plan !== 'success') {
    todo.push('- **Plan:** open the plan comments for the reason. If there is no plan comment, the job failed before planning (for example AWS sign-in), so check the log and that `AWS_PLAN_ROLE_ARN` is correct.');
  }
  if (todo.length > 0) {
    todo.push('- If the log shows a timeout or rate limit, use "Re-run failed jobs". The pipeline already retried it 3 times.');
  }

  const body = `${marker}\n### Terraform PR checks\n_Commit ${sha.slice(0, 7)}_\n\n| Step | Result |\n| --- | --- |\n${rows.join('\n')}\n` +
    (todo.length ? `\n**What to do next**\n${todo.join('\n')}` : '\nAll checks passed.');
  await upsertComment({ github, context }, marker, body);
};
