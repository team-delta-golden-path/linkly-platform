// Posts one comment on the merged PR: what was applied, what failed, where the logs are and what to do next.
const { upsertComment } = require('./comment-helpers');

const ENVIRONMENTS = ['dev', 'prod'];

// Works out what happened in one environment from which steps ran, were skipped or failed.
function describe(job, runUrl, env) {
  const steps = job.steps || [];
  const conclusion = name => (steps.find(s => s.name === name) || {}).conclusion;

  if (job.conclusion === 'success') {
    if (conclusion('Terraform init') === 'skipped') return { result: 'skipped, not the latest commit', stale: true };
    if (conclusion('Terraform plan') === 'skipped') return { result: 'skipped, nothing is built there' };
    if (conclusion('Terraform apply') === 'success') return { result: 'applied' };
    return { result: 'no changes to apply' };
  }

  const failed = steps.find(s => s.conclusion === 'failure');
  const where = failed ? failed.name : 'an unknown step';
  let next;
  if (where === 'Log in to AWS') {
    next = `- **${env}:** the AWS login failed. Check that the apply role exists and that bootstrap is up.`;
  } else if (where === 'Terraform apply') {
    next = `- **${env}:** read the error in the job summary. AWS may be partly changed. If it was a timeout or rate limit, use "Re-run failed jobs" (it plans again and carries on, and skips itself if a newer commit has landed on main). Otherwise fix it with a new reviewed PR.`;
  } else {
    next = `- **${env}:** see the log. If it was a timeout or rate limit, use "Re-run failed jobs".`;
  }
  return { result: `**FAILED** at ${where}`, next };
}

module.exports = async ({ github, context, core }) => {
  // A manual run is not tied to a PR. Its results are in the run summary.
  if (context.eventName !== 'push') {
    core.info('Manual run. Not posting on a PR.');
    return;
  }

  const { owner, repo } = context.repo;

  // A push to main is not a pull request event, so find the PR that this commit came from.
  const { data: prs } = await github.rest.repos.listPullRequestsAssociatedWithCommit({
    owner,
    repo,
    commit_sha: context.sha,
  });
  const pr = prs.find(p => p.merged_at && p.base.ref === 'main');
  if (!pr) {
    core.info('No merged PR for this commit (a direct push?). Not posting.');
    return;
  }

  const marker = '<!-- terraform-apply-status -->';
  const runUrl = `${context.serverUrl}/${owner}/${repo}/actions/runs/${context.runId}`;

  const jobs = await github.paginate(github.rest.actions.listJobsForWorkflowRun, {
    owner,
    repo,
    run_id: context.runId,
    per_page: 100,
  });

  const rows = [];
  const todo = [];
  let stale = false;
  for (const env of ENVIRONMENTS) {
    const job = jobs.find(j => j.name === `Apply (${env})`);
    const link = job && job.html_url ? `[log](${job.html_url})` : `[full run](${runUrl})`;
    let result;

    if (!job || job.conclusion === 'skipped' || job.conclusion === 'cancelled' || job.status !== 'completed') {
      result = 'did not run';
      if (env === 'prod') todo.push('- **Prod:** it starts only after dev succeeds, so it did not run.');
    } else {
      const d = describe(job, runUrl, env);
      result = d.result;
      if (d.stale) stale = true;
      if (d.next) todo.push(d.next);
    }
    rows.push(`| Terraform apply (${env}) | ${result} | ${link} |`);
  }

  // A re-run of an old run must not overwrite the comment from the run that was current.
  if (stale) {
    core.info('This run is for an older commit than the latest on main. Not posting.');
    return;
  }

  const body = `${marker}\n### Terraform apply\n_Commit ${context.sha.slice(0, 7)} · [full run](${runUrl})_\n\n| Step | Result | Details |\n| --- | --- | --- |\n${rows.join('\n')}\n` +
    (todo.length ? `\n**What to do next**\n${todo.join('\n')}` : '\nAll done.');

  // upsertComment reads context.repo and context.issue.number. A push has no issue, so pass the PR number.
  await upsertComment({ github, context: { repo: context.repo, issue: { number: pr.number } } }, marker, body);
};
