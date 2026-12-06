#The MIT License (MIT)
#
#Copyright (c) 2026 rick barrette
#
#Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
#
#The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
#
#THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

# Load the Redmine helper
require File.expand_path('../../../test/test_helper', __dir__)

LIVE_ISSUE_FIXTURES = %i[projects users email_addresses user_preferences members member_roles roles enabled_modules
                         trackers projects_trackers issue_statuses issues enumerations workflows journals
                         journal_details custom_fields custom_fields_projects custom_fields_trackers
                         custom_values].freeze

# jsmith opens an issue's edit form; dlopper changes the issue before jsmith saves it.
module LiveIssueTestHelper
  def jsmith = User.find(2)
  def dlopper = User.find(3)

  # What jsmith's form holds when opened now
  def open_form(issue)
    issue.reload
    { lock_version: issue.lock_version.to_s, last_journal_id: issue.last_journal_id.to_s,
      status_id: issue.status_id.to_s, assigned_to_id: issue.assigned_to_id.to_s,
      cf: issue.custom_field_values.to_h { |v| [v.custom_field_id.to_s, v.value.to_s] } }
  end

  def change_as(user, issue, **attributes)
    issue = Issue.find(issue.id)
    issue.init_journal(user)
    cfs = attributes.delete(:custom_field_values)
    issue.custom_field_values = cfs if cfs
    issue.assign_attributes(attributes)
    issue.save!
    issue
  end
end
