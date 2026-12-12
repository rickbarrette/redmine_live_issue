# Live issues

Two people often work on the same issue at once. Redmine keeps both people's changes, even if you had the issue open for a while before saving.

## When someone else changes an issue you have open

A yellow bar appears at the top of the issue, and above the edit form if you're editing: for example, "Dave changed Status, Assignee." The issue checks for changes every {{qbo_value(live_issue.seconds)}} seconds while it's on screen, and right away when you come back to it.

The issue updates itself: status, fields, description and history show the new values without reloading. If you're editing, fields you haven't changed in the form are updated too. Fields you did change keep your values, and anything you're typing is left alone.

## Saving after someone else's change

Just save. Redmine keeps both people's changes: theirs to the fields you didn't touch, and yours to the fields you changed. A note after saving says whose changes were kept.

## When you both changed the same field

If you both changed the same field to different values (say, they set the status to Assigned and you set it to Resolved), Redmine stops and shows the fields you both changed, with their value (**Now**) and **Yours**.

* To go with theirs, change the field in the form to match **Now** and click **Submit**.
* To go with yours, check with them first. Then reload the issue (your other changes are saved once you submit with theirs) and change the field again.
* Your notes are never lost: **Add my notes and discard my other changes** saves just the note.

> [!CAUTION]
> **Apply my changes anyway** overwrites their change, and is available to {{qbo_value(live_issue.overwrite)}}.
