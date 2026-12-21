// Posts one status comment: what passed, what failed, where the log is and what to do next.
const { isLatestCommit, upsertComment } = require('./comment-helpers');

module.exports = async ({ github, context, core }) => {
  if (!(await isLatestCommit({ github, context, core }))) return;

  const sha = context.payload.pull_request.head.sha;
  const marker = '<!-- terraform-pr-status -->';
  const runUrl = `${context.serverUrl}/${context.repo.owner}/${context.repo.repo}/actions/runs/${context.runId}`;

  // Link each row to its own job log. Fall back to the run page if the job list cannot be read.
  const jobUrl = {};
  try {
    const jobs = await github.paginate(github.rest.actions.listJobsForWorkflowRun, {
      ...context.repo,
      run_id: context.runId,
      per_page: 100,
    });
    for (const j of jobs) jobUrl[j.name] = j.html_url;
  } catch (e) {
    core.warning(`Could not list the jobs, linking the run page instead: ${e.message}`);
  }
  const link = (name, text = 'log') => `[${text}](${jobUrl[name] || runUrl})`;

  const nextAction = {
    'Terraform fmt': 'Run `terraform fmt -recursive` and push.',
    'Terraform validate': 'Fix the error in the log. This is a code problem, so retrying will not help.',
    'TFLint': 'Fix the finding, or disable the rule in `.tflint.hcl` with a reason.',
    'Trivy': 'Fix the finding. If it must stay, add a justified `#trivy:ignore:<id>` comment and say why in the PR description.',
  };
  const checks = [
    ['Terraform fmt', process.env.FMT],
    ['Terraform validate', process.env.VALIDATE],
    ['TFLint', process.env.TFLINT],
    ['Trivy', process.env.TRIVY],
  ];
  const notRun = r => r === 'skipped' || r === '';
  const label = r => r === 'success' ? 'passed' : (notRun(r) ? 'did not run' : 'FAILED');

  const rows = checks.map(([name, r]) => `| ${name} | ${label(r)} | ${link(name)} |`);

  const plan = process.env.PLAN;
  const checksFailed = checks.some(([, r]) => r !== 'success');
  const planText = plan === 'success' ? 'passed'
    : plan === 'skipped' ? (checksFailed ? 'not run, a check failed' : 'not run')
    : 'FAILED';
  const planLinks = plan === 'skipped' ? '' : `${link('Plan (dev)', 'dev log')} / ${link('Plan (prod)', 'prod log')} / ${link('Plan (repositories)', 'repositories log')}`;
  rows.push(`| Terraform plan (dev, prod and repositories) | ${planText} | ${planLinks} |`);

  const todo = [];
  for (const [name, r] of checks) {
    if (r !== 'success' && !notRun(r)) todo.push(`- **${name}:** ${nextAction[name]}`);
  }
  if (plan === 'skipped' && checksFailed) {
    todo.push('- **Plan:** it starts once every check passes. Any plan comment on this PR is from an earlier commit.');
  } else if (plan !== 'success') {
    todo.push('- **Plan:** open the plan comments for the reason. If there is no plan comment, the job failed before planning (for example AWS sign-in), so check the log and that the role ARN in the workflow is correct.');
  }
  if (todo.length > 0) {
    todo.push('- If the log shows a timeout or rate limit, use "Re-run failed jobs". The pipeline already retried it 3 times.');
  }

  const body = `${marker}\n### Terraform PR checks\n_Commit ${sha.slice(0, 7)} · [full run](${runUrl})_\n\n| Step | Result | Details |\n| --- | --- | --- |\n${rows.join('\n')}\n` +
    (todo.length ? `\n**What to do next**\n${todo.join('\n')}` : '\nAll checks passed.');
  await upsertComment({ github, context }, marker, body);
}