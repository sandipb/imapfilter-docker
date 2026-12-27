#!/bin/bash
set -o errexit
set -o nounset
set -o pipefail

branch=maintenance/debian-packages
title='fix: refresh Debian packages'
repo="repos/$GITHUB_REPOSITORY"
paths=(packages/packages-{amd64,arm64}.txt IMAPFILTER_VERSION)

# The release may lag main, or a previous run may already have proposed the same files.
changes() {
    local path
    for path in "${paths[@]}"; do
        [[ -f $path ]] || continue
        if [[ $(git hash-object "$path") != "$(git rev-parse --verify -q "$1:$path")" ]]; then
            jq -n --arg path "$path" --rawfile content "$path" '{path: $path, contents: ($content | @base64)}'
        fi
    done | jq -s .
}

pr=$(gh api -X GET "$repo/pulls" -f state=open -f base=main -f head="$GITHUB_REPOSITORY_OWNER:$branch" --jq '.[0].number // empty')
files=$(changes HEAD)
if [[ $files == '[]' ]]; then
    if [[ -n $pr ]]; then
        gh api -X PATCH "$repo/pulls/$pr" -f state=closed --silent
    fi
    echo 'No new package changes.'
    exit 0
fi

head=$(git rev-parse HEAD)
if [[ -n $pr ]]; then
    head=$(git rev-parse "refs/remotes/origin/$branch")
    files=$(changes "$head")
    if [[ $files == '[]' ]]; then
        echo "PR #$pr is up to date."
        exit 0
    fi
elif git show-ref --verify --quiet "refs/remotes/origin/$branch"; then
    # Reuse the automation branch after a squash merge or closed PR.
    gh api -X PATCH "$repo/git/refs/heads/$branch" -f sha="$head" -F force=true --silent
else
    gh api "$repo/git/refs" -f ref="refs/heads/$branch" -f sha="$head" --silent
fi

# GitHub signs commits made through createCommitOnBranch. Reject a concurrent head change.
body="Fresh amd64 and arm64 builds differ from $RELEASE_TAG.
Compared installed packages and checked both IMAPFilter versions.
No documentation changes needed for this package refresh."
jq -n --arg body "$body" --arg repo "$GITHUB_REPOSITORY" --arg branch "$branch" --arg head "$head" \
    --arg title "$title" --argjson files "$files" '{
    query: "mutation($input: CreateCommitOnBranchInput!) { createCommitOnBranch(input: $input) { commit { url } } }",
    variables: {input: {
        branch: {repositoryNameWithOwner: $repo, branchName: $branch}, expectedHeadOid: $head,
        message: {headline: $title, body: $body}, fileChanges: {additions: $files}
    }}
}' | gh api graphql --input -

if [[ -z $pr ]]; then
    gh api "$repo/pulls" -f title="$title" -f base=main -f head="$branch" \
        -f body="$body" --jq .html_url
fi
