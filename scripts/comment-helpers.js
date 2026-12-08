// Shared by the two comment scripts.

// False if a newer commit has been pushed, so old results never overwrite new ones.
async function isLatestCommit({ github, context, core }) {
  const sha = context.payload.pull_request.head.sha;
  const { data: pr } = await github.rest.pulls.get({
    owner: context.repo.owner,
    repo: context.repo.repo,
    pull_number: context.issue.number,
  });
  if (pr.head.sha !== sha) {
    core.info('A newer commit exists. Not posting.');
    return false;
  }
  return true;
}

// Updates the comment that starts with the marker, or creates it.
async function upsertComment({ github, context }, marker, body) {
  const { owner, repo } = context.repo;
  const issue_number = context.issue.number;
  const comments = await github.paginate(github.rest.issues.listComments, { owner, repo, issue_number });
  const existing = comments.find(c => c.body && c.body.startsWith(marker));
  if (existing) {
    await github.rest.issues.updateComment({ owner, repo, comment_id: existing.id, body });
  } else {
    await github.rest.issues.createComment({ owner, repo, issue_number, body });
  }
}

module.exports = { isLatestCommit, upsertComment };
