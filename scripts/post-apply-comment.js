// Posts one comment on the merged PR: what was applied, what failed, where the logs are and what to do next.
const { upsertComment } = require('./comment-helpers');

const ENVIRONMENTS = ['dev', 'prod'];

module.exports = async ({ github, context, core }) => {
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
  for (const env of ENVIRONMENTS) {
    const job = jobs.find(j => j.name === `Apply (${env})`);
    const link = job ? `[log](${job.html_url})` : `[full run](${runUrl})`;
    let result;

    if (!job || job.conclusion === 'skipped' || job.conclusion === 'cancelled' || job.status !== 'completed') {
      result = 'did not run';
      if (env === 'prod') todo.push('- **Prod:** it starts only after dev succeeds, so it did not run.');
    } else if (job.conclusion === 'success') {
      const applyStep = (job.steps || []).find(s => s.name === 'Terraform apply');
      result = applyStep && applyStep.conclusion === 'success' ? 'applied' : 'no changes to apply';
    } else {
      const failed = (job.steps || []).find(s => s.conclusion === 'failure');
      const where = failed ? failed.name : 'an unknown step';
      result = `**FAILED** at ${where}`;
      if (where === 'Log in to AWS') {
        todo.push(`- **${env}:** the AWS login failed. Check that the apply role exists and that bootstrap is up.`);
      } else if (where === 'Terraform apply') {
        todo.push(`- **${env}:** read the error in the job summary. AWS may be partly changed. If it was a timeout or rate limit, use "Re-run failed jobs" (it plans again and carries on, and skips itself if a newer commit has landed on main). Otherwise fix it with a new reviewed PR.`);
      } else {
        todo.push(`- **${env}:** see the log. If it was a timeout or rate limit, use "Re-run failed jobs".`);
      }
    }
    rows.push(`| Terraform apply (${env}) | ${result} | ${link} |`);
  }

  const body = `${marker}\n### Terraform apply\n_Commit ${context.sha.slice(0, 7)} · [full run](${runUrl})_\n\n| Step | Result | Details |\n| --- | --- | --- |\n${rows.join('\n')}\n` +
    (todo.length ? `\n**What to do next**\n${todo.join('\n')}` : '\nAll applied.');

  // upsertComment reads context.repo and context.issue.number. A push has no issue, so pass the PR number.
  await upsertComment({ github, context: { repo: context.repo, issue: { number: pr.number } } }, marker, body);
};
