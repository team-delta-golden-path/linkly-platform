// Posts one comment on the merged PR: what happened in one environment, where the log is and what to do next.
// APPLY_ENV is dev or prod. For prod, APPLY_SHA is the commit dev was applied from, which is the PR to comment on.
const { upsertComment } = require('./comment-helpers');

// Works out what happened in one environment from which steps ran, were skipped or failed.
function describe(job, runUrl, env) {
  const steps = job.steps || [];
  const conclusion = name => (steps.find(s => s.name === name) || {}).conclusion;

  if (job.conclusion === 'success') {
    if (conclusion('Terraform init') === 'skipped') return { result: 'skipped, not the latest commit', stale: true };

    if (env === 'repositories') {
      if (conclusion('Initialise service repositories') !== 'success') {
        return {
          result: '**INCOMPLETE**',
          next: '- **Repositories:** repository initialisation did not complete. Check the workflow log.'
        };
      }

      if (conclusion('Terraform apply') === 'success') {
        return { result: 'applied and repository initialisation completed' };
      }

      return { result: 'no Terraform changes; repository initialisation completed' };
    }

    if (conclusion('Terraform apply') === 'success') return { result: 'applied' };
    return { result: 'no changes to apply' };
  }

  const failed = steps.find(s => s.conclusion === 'failure');
  const where = failed ? failed.name : 'an unknown step';
  let next;
  if (where === 'Log in to AWS') {
    next = `- **${env}:** the AWS login failed. Check that the apply role exists and that bootstrap is up.`;
  } else if (where === 'Check dev has this code') {
    next = `- **${env}:** prod was not applied. Dev has not had this code yet, or its last apply did not succeed. See the job summary, fix dev first, then run this again.`;
  } else if (where === 'Stop if a promotion would change anything else') {
    next = `- **${env}:** the promotion stopped because prod has other changes waiting. The log lists them. Review them, run **Terraform apply (prod)**, then run **Promote services (prod)**.`;
  } else if (where === 'Terraform apply') {
    next = `- **${env}:** read the error in the job summary. Resources may be partly changed. If it was a timeout or rate limit, use "Re-run failed jobs" (it plans again and carries on, and skips itself if a newer commit has landed on main). Otherwise fix it with a new reviewed PR.`;
  } else if (where === 'Generate repository provisioner token') {
    next = '- **Repositories:** check the provisioner GitHub App credentials, installation and permissions.';
  } else if (where === 'Resolve template version') {
    next = '- **Repositories:** check that the configured template version exists and the provisioner App can access it.';
  } else if (where === 'Initialise service repositories') {
    next = '- **Repositories:** Terraform may have provisioned the repositories successfully. Check the initialisation error and re-run the failed job after resolving it. Do not manually recreate the repositories.';
  } else {
    next = `- **${env}:** see the log. If it was a timeout or rate limit, use "Re-run failed jobs".`;
  }
  return { result: `**FAILED** at ${where}`, next };
}

module.exports = async ({ github, context, core }) => {
  const env = process.env.APPLY_ENV;
  if (!['dev', 'prod', 'repositories'].includes(env)) {
    core.setFailed('APPLY_ENV must be dev, prod or repositories.');
    return;
  }

  // A manual dev run is not tied to a PR. A prod run is always manual, so it is the one manual run that posts.
  if (context.eventName !== 'push' && env !== 'prod') {
    core.info('Manual run. Not posting on a PR.');
    return;
  }

  const { owner, repo } = context.repo;

  // Neither a push nor a manual run is a pull request event, so find the PR from a commit.
  // Prod uses the commit dev was applied from, which is the PR whose code was just checked in dev.
  const sha = process.env.APPLY_SHA || context.sha;
  const { data: prs } = await github.rest.repos.listPullRequestsAssociatedWithCommit({
    owner,
    repo,
    commit_sha: sha,
  });
  const pr = prs.find(p => p.merged_at && p.base.ref === 'main');
  if (!pr) {
    core.info('No merged PR for this commit (a direct push?). Not posting.');
    return;
  }

  const marker = `<!-- terraform-apply-status-${env} -->`;
  const runUrl = `${context.serverUrl}/${owner}/${repo}/actions/runs/${context.runId}`;

  const jobs = await github.paginate(github.rest.actions.listJobsForWorkflowRun, {
    owner,
    repo,
    run_id: context.runId,
    per_page: 100,
  });

  const job = jobs.find(j => j.name === `Apply (${env})`);
  const link = job && job.html_url ? `[log](${job.html_url})` : `[full run](${runUrl})`;
  const todo = [];
  let result;

  if (!job || job.conclusion === 'skipped' || job.conclusion === 'cancelled' || job.status !== 'completed') {
    result = 'did not run';
  } else {
    const d = describe(job, runUrl, env);
    // A re-run of an old run must not overwrite the comment from the run that was current.
    if (d.stale) {
      core.info('This run is for an older commit than the latest on main. Not posting.');
      return;
    }
    result = d.result;
    if (d.next) todo.push(d.next);
    if (env === 'dev' && !d.next) {
      todo.push('- **Dev:** check dev. When you are happy, run **Terraform apply (prod)** from the Actions tab on `main`.');
    }
  }

  const body = `${marker}\n### Terraform apply (${env})\n_Commit ${context.sha.slice(0, 7)} · [full run](${runUrl})_\n\n| Step | Result | Details |\n| --- | --- | --- |\n| Terraform apply (${env}) | ${result} | ${link} |\n` +
    (todo.length ? `\n**What to do next**\n${todo.join('\n')}` : '\nAll done.');

  // upsertComment reads context.repo and context.issue.number. A push has no issue, so pass the PR number.
  await upsertComment({ github, context: { repo: context.repo, issue: { number: pr.number } } }, marker, body);
};
