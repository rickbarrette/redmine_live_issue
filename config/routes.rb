# What changed on an issue since its page was opened (live_issue.js)
get 'issues/:issue_id/live_changes', to: 'live_issue_changes#show', as: :issue_live_changes
