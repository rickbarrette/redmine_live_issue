#The MIT License (MIT)
#
#Copyright (c) 2026 rick barrette
#
#Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
#
#The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
#
#THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

module RedmineLiveIssue
  # The staff guide in doc/. redmine_qbo's {{qbo_doc_index}} wiki macro lists it through the :qbo_docs hook, and
  # {{qbo_value(live_issue.*)}} shows these settings in it. Without redmine_qbo nothing calls these hooks.
  class DocsHookListener < Redmine::Hook::Listener
    def qbo_docs(_context = {})
      { name: 'live_issue', title: 'Live issues', plugin: :redmine_live_issue, position: 220 }
    end

    def qbo_doc_values(_context = {})
      who = { 'everyone' => 'anyone', 'admins' => 'administrators only', 'nobody' => 'nobody' }
      { 'live_issue.seconds' => RedmineLiveIssue.poll_seconds.to_s,
        'live_issue.overwrite' => who[RedmineLiveIssue.overwrite] }
    end
  end
end
