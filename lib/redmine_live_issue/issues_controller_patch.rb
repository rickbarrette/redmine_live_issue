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
  # Saving an issue form opened before someone else's change merges the two (Merge) instead of stopping at
  # Redmine's conflict page. The page still comes up for real clashes (both changed the same field); then
  # "Apply my changes anyway" is allowed only as the overwrite setting says.
  module IssuesControllerPatch
    def update
      super
      merged = @live_issue_merge&.kept
      return unless merged.present? && response.redirect?

      names = merged.map { |field| RedmineLiveIssue.field_label(field.key) }
      people = @issue.journals_after(params[:last_journal_id]).where.not(user_id: User.current.id)
                     .includes(:user).map { |j| j.user.name }.uniq
      message = l(:notice_live_issue_merged, fields: names.to_sentence,
                                             people: people.presence&.to_sentence || l(:label_live_issue_someone))
      # Redmine shows flash messages as HTML, and the names are what people typed
      flash[:notice] = [flash[:notice], ERB::Util.h(message)].compact.join(' ')
    end

    private

    def update_issue_from_params
      live_issue_merge if action_name == 'update'
      super
    end

    def live_issue_merge
      attributes = params[:issue]
      if params[:conflict_resolution] == 'overwrite' && !RedmineLiveIssue.overwrite_allowed?(User.current)
        params.delete(:conflict_resolution)
      end
      return if %w[add_notes cancel].include?(params[:conflict_resolution])
      return unless params[:last_journal_id] && Merge.stale?(@issue, attributes)

      @live_issue_merge = Merge.new(@issue, attributes, params[:last_journal_id])
      merged = @live_issue_merge.apply
      Rails.logger.info "[LiveIssue] ##{@issue.id} saved by user ##{User.current.id} after another change: " \
                        "#{merged ? 'merged' : 'conflict'} (kept others' #{@live_issue_merge.kept.map(&:key).inspect}, " \
                        "clashes #{@live_issue_merge.clashes.map(&:key).inspect})"
    end
  end
end
