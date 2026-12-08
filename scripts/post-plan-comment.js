// Posts the Terraform plan for one environment as a PR comment.
const fs = require('fs');
const { isLatestCommit, upsertComment } = require('./comment-helpers');

module.exports = async ({ github, context, core }) => {
  if (!(await isLatestCommit({ github, context, core }))) return;

  const env = process.env.ENVIRONMENT;
  const exit = process.env.PLAN_EXIT;
  const stage = process.env.PLAN_STAGE;
  const sha = context.payload.pull_request.head.sha;
  const marker = `<!-- terraform-plan:${env} -->`;

  const states = {
    '0': ['No changes', ''],
    '2': ['Changes to review', ''],
    '75': ['FAILED (temporary problem, retried 3 times)',
           'Next action: click "Re-run failed jobs" on the Actions run. If it keeps failing, tell a platform engineer.'],
    '1': ['FAILED (permanent)',
          'Next action: fix the error below and push again. Retrying will not help.'],
  };
  const [status, nextAction] = states[exit] || [`FAILED (unknown result ${exit})`, 'Next action: read the Actions log.'];
  const failed = exit !== '0' && exit !== '2';

  // Comments are limited to about 65,000 characters.
  const limit = 60000;
  let plan = fs.readFileSync(process.env.PLAN_FILE, 'utf8');
  let note = '';
  if (plan.length > limit) {
    plan = plan.slice(0, limit);
    note = `\n\n_Plan trimmed to fit in a comment. Full output: ${context.serverUrl}/${context.repo.owner}/${context.repo.repo}/actions/runs/${context.runId}_`;
  }

  let head = `### Terraform plan: \`${env}\` - ${status}\n_Commit ${sha.slice(0, 7)}_`;
  if (failed) {
    const lines = plan.split('\n');
    const i = Math.max(lines.findIndex(l => /Error/.test(l)), 0);
    const reason = lines.slice(i, i + 12).join('\n');
    head += `\n\n**Failed step:** terraform ${stage}\n\n**Reason:**\n\`\`\`\n${reason}\n\`\`\`\n**${nextAction}**`;
  }

  const body = `${marker}\n${head}\n\n<details><summary>Show full output</summary>\n\n\`\`\`\n${plan}\n\`\`\`\n</details>${note}`;
  await upsertComment({ github, context }, marker, body);
};
