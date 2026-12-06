#The MIT License (MIT)
#
#Copyright (c) 2026 rick barrette
#
#Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
#
#The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
#
#THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

# What changed on an issue since its page was opened (since: the page's newest history entry), for live_issue.js:
# who changed what, for the banner, and the changed fields' values now, as the edit form names them, so fields the
# person hasn't touched in the form can be brought up to date.
class LiveIssueChangesController < ApplicationController
  helper :issues
  helper :custom_fields

  def show
    @issue = Issue.visible.find_by(id: params[:issue_id])
    return render_404 unless @issue

    journals = @issue.journals_after(params[:since]).includes(:user, :details).to_a
    journals.reject!(&:private_notes?) unless User.current.allowed_to?(:view_private_notes, @issue.project)

    changes = []
    keys = []
    journals.each do |journal|
      details = journal.visible_details(User.current).select { |d| %w[attr cf].include?(d.property) }
      keys |= details.map { |d| [d.property, d.prop_key.to_s] }
      fields = details.map { |d| RedmineLiveIssue.field_label([d.property, d.prop_key.to_s]) }.uniq
      next if fields.empty? && journal.notes.blank?

      changes << { user: journal.user == User.current ? l(:label_live_issue_you) : journal.user.name,
                   fields: fields, notes: journal.notes.present?, at: journal.created_on.to_i }
    end

    render json: { lock_version: @issue.lock_version, changes: changes, values: keys.filter_map { |key| form_value(key) } }
  end

  private

  # The field's value now, named as in the issue form
  def form_value(key)
    property, name = key
    if property == 'attr'
      return nil unless @issue.respond_to?(name)

      value = @issue.send(name)
      value = view_context.format_hours(value) if name == 'estimated_hours' && value
      { name: "issue[#{name}]", value: value.to_s }
    else
      field = @issue.available_custom_fields.detect { |f| f.id.to_s == name }
      return nil unless field

      value = @issue.custom_field_value(field)
      if field.multiple?
        { name: "issue[custom_field_values][#{name}][]", value: Array(value).map(&:to_s) }
      else
        { name: "issue[custom_field_values][#{name}]", value: value.to_s }
      end
    end
  end
end
