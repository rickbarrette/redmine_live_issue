# Redmine Live Issue

Issues that stay current, so a technician who didn't reload an issue before saving doesn't wipe out someone else's change.

## Features

- **Merging stale saves:** Redmine stops a save from a form opened before someone else's change and offers "Apply my changes anyway", which overwrites the other person's changes. This plugin merges instead. The form carries the newest history entry when it was opened; the history since then says which fields others changed and what each was before. A field the form still has at its old value wasn't touched, so the other change is kept. The save goes through with both people's changes, and a notice says whose changes were kept. Only fields both people changed to different values are a clash: Redmine's conflict page then lists them with both values. Works for every field Redmine records in the history: status, assignee, custom fields, and the rest. A change that left no history (rare) falls back to Redmine's conflict page.
- **Live changes on the issue page:** an open issue checks for changes every *Check for changes every* seconds (default 30) while in view, and when it comes back into view. A banner (above the issue and above the edit form) says who changed what. The page updates in place: the status badge, subject, fields, description and history are swapped in from a fresh copy of the page (scripts in them run again; the selected history tab is kept), so no reload is needed. Notes boxes, relation fields and the edit form are left alone. Fields in the edit form the person hasn't changed get the new values, so the form doesn't carry old ones back. If the fresh copy can't be read, the banner offers Reload instead.
- **Who may overwrite:** the *Apply my changes anyway* setting decides who still gets that choice on the conflict page: everyone (as Redmine), administrators only (default) or nobody. The server enforces it too.

Stands alone: needs no other plugin. With redmine_qbo installed, the staff guide in `doc/` shows in its wiki guide (the `:qbo_docs` hook).

## How it hooks in

- `IssuesController#update_issue_from_params` (prepended): merges a stale form's `params[:issue]` before Redmine applies it (`RedmineLiveIssue::Merge`). Logged as `[LiveIssue]`.
- `issues/_conflict.html.erb` is overridden: the clash table, and the overwrite choice per the setting. Kept in step with Redmine 7.0's version.
- `view_issues_show_details_bottom`: the page's data for `live_issue.js`; `GET /issues/:id/live_changes?since=<journal id>` answers who changed what and the changed fields' values as the form names them. Private notes and fields hidden from the person are left out.

## Installation

Copy to `plugins/redmine_live_issue` and restart Redmine. No migrations.

## Staff guide

`doc/01-live-issues.md`.

## License

MIT
