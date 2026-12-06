#The MIT License (MIT)
#
#Copyright (c) 2026 rick barrette
#
#Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
#
#The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
#
#THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

module LiveIssueHelper
  # A field's value as people read it: names instead of ids, custom fields formatted as Redmine shows them
  def live_issue_value_text(issue, key, value)
    property, name = key
    value = value.to_a if value.respond_to?(:to_ary)
    return '-' if value.blank? || value == '__none__'

    if property == 'cf'
      field = CustomField.find_by(id: name)
      return value.to_s unless field

      show_value(CustomFieldValue.new(custom_field: field, customized: issue, value: value), false)
    else
      klass = { 'status_id' => IssueStatus, 'assigned_to_id' => Principal, 'tracker_id' => Tracker,
                'priority_id' => IssuePriority, 'category_id' => IssueCategory, 'fixed_version_id' => Version }[name]
      value = User.current.id if name == 'assigned_to_id' && value == 'me'
      klass ? (klass.find_by(id: value)&.name || value.to_s) : value.to_s
    end
  end
end
