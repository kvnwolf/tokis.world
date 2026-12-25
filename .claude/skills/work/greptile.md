# Greptile on GitHub — the calls `/work` makes while shipping

Greptile (author `greptile-apps`; `greptile-apps[bot]` in the REST API) reviews a PR on its own a few minutes after it is opened ready for review, and reports through three surfaces: inline findings as review threads, one summary comment it edits in place, and, when a finding sits on a line the diff does not cover, a second comment listing it. It also posts a `Greptile Review` check. `N` is the PR number; `OWNER` and `REPO` come from `gh repo view --json owner,name`; replace the thread ids as needed.

## Read open threads

```bash
gh api graphql -f query='
{
  repository(owner: "OWNER", name: "REPO") {
    pullRequest(number: N) {
      headRefOid
      reviewThreads(first: 50) {
        nodes {
          id isResolved isOutdated path line
          comments(first: 10) { nodes { author { login } body } }
        }
      }
    }
  }
}'
```

Threads with `isResolved: false` are the open findings. `isOutdated: true` means a later push already changed those lines; check the newer code covers the point before resolving.

## Read the summary and the outside-diff comment

```bash
gh pr view N --json comments -q '.comments[] | select(.author.login=="greptile-apps") | .body'
```

The summary body carries `Confidence Score: X/5` and a footer `Last reviewed commit: [...](https://github.com/OWNER/REPO/commit/<full sha>)`. That SHA is the freshness gate.

The outside-diff comment, when there is one, lists each finding with its file and line, and drops one once its file changes; `No findings outside the diff remain.` means it is clear. Its findings have no thread to reply on: answer them in the re-review comment below.

## Reply on a thread, then resolve it

```bash
gh api graphql -f query='
mutation {
  addPullRequestReviewThreadReply(input: {
    pullRequestReviewThreadId: "PRRT_...",
    body: "@greptileai Fixed in <sha>: <what changed and why>."
  }) { comment { id } }
}'

gh api graphql -f query='
mutation {
  resolveReviewThread(input: { threadId: "PRRT_..." }) { thread { isResolved } }
}'
```

## Request a fresh review

```bash
gh pr comment N --body "@greptileai review — pushed <sha> addressing <what>."
```

Any top-level comment that opens with `@greptileai` triggers a review within a few minutes, and the summary's footer moves to the new HEAD. The summary's Retrigger link needs the user's own Greptile session, so the comment is the only trigger available to the agent.
