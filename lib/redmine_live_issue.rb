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
  # overwrite: who may still choose "Apply my changes anyway" on the conflict page: everyone (as Redmine),
  # admins, or nobody. poll_seconds: how often an open issue page checks for changes.
  DEFAULTS = { 'overwrite' => 'admins', 'poll_seconds' => '30' }.freeze
  OVERWRITE_CHOICES = %w[everyone admins nobody].freeze

  def self.setup
    IssuesController.prepend RedmineLiveIssue::IssuesControllerPatch
    IssuesController.helper LiveIssueHelper
    RedmineLiveIssue::Hooks
    RedmineLiveIssue::DocsHookListener
  end

  def self.settings
    DEFAULTS.merge((Setting.plugin_redmine_live_issue || {}).to_h.compact_blank)
  end

  def self.overwrite
    OVERWRITE_CHOICES.include?(settings['overwrite']) ? settings['overwrite'] : DEFAULTS['overwrite']
  end

  def self.overwrite_allowed?(user)
    case overwrite
    when 'everyone' then true
    when 'admins' then user.admin?
    else false
    end
  end

  def self.poll_seconds
    settings['poll_seconds'].to_i.clamp(10, 600)
  end

  # "Status", "Assignee", or a custom field's name, for a history key ['attr', 'status_id'] / ['cf', '3']
  def self.field_label(key)
    property, name = key
    if property == 'cf'
      CustomField.find_by(id: name)&.name || name
    else
      ::I18n.t("field_#{name.to_s.sub(/_id\z/, '')}", default: name.to_s.humanize)
    end
  end
end
