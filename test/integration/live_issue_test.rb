require File.expand_path('../test_helper', __dir__)

class LiveIssueTest < Redmine::IntegrationTest
  include LiveIssueTestHelper
  fixtures(*LIVE_ISSUE_FIXTURES)

  setup do
    @issue = Issue.find(1)
    @previous = Setting.plugin_redmine_live_issue
  end

  teardown do
    Setting.plugin_redmine_live_issue = @previous
  end

  def save_form(form, conflict_resolution: nil, **changes)
    issue = { lock_version: form[:lock_version], status_id: form[:status_id], assigned_to_id: form[:assigned_to_id],
              custom_field_values: form[:cf], notes: '' }.merge(changes)
    params = { issue: issue, last_journal_id: form[:last_journal_id] }
    params[:conflict_resolution] = conflict_resolution if conflict_resolution
    put "/issues/#{@issue.id}", params: params
  end

  test "changes to different fields both save, without the conflict page" do
    form = open_form(@issue)
    change_as dlopper, @issue, status_id: 2
    log_user 'jsmith', 'jsmith'
    save_form form, assigned_to_id: '3', notes: 'Took it'
    assert_redirected_to "/issues/#{@issue.id}"
    assert_match(/Dave Lopper changed Status meanwhile/, flash[:notice])
    @issue.reload
    assert_equal 2, @issue.status_id, "dlopper's status stays"
    assert_equal 3, @issue.assigned_to_id
    assert_equal 'Took it', @issue.journals.last.notes
  end

  test "a custom field someone else filled in isn't blanked by a stale form" do
    form = open_form(@issue)
    change_as dlopper, @issue, custom_field_values: { '2' => 'Engine out' }
    log_user 'jsmith', 'jsmith'
    save_form form, status_id: '2'
    assert_redirected_to "/issues/#{@issue.id}"
    @issue.reload
    assert_equal 'Engine out', @issue.custom_field_value(CustomField.find(2))
    assert_equal 2, @issue.status_id
  end

  test "a real clash shows both values, and only admins may overwrite by default" do
    form = open_form(@issue)
    change_as dlopper, @issue, status_id: 2
    log_user 'jsmith', 'jsmith'
    save_form form, status_id: '3'
    assert_response :success
    assert_select '.live-issue-clashes td', text: 'Status'
    assert_select '.live-issue-clashes td', text: IssueStatus.find(2).name
    assert_select '.live-issue-clashes td', text: IssueStatus.find(3).name
    assert_select 'input[name=conflict_resolution][value=overwrite]', 0
    assert_select 'input[name=conflict_resolution][value=cancel]'

    # Forcing it anyway doesn't overwrite
    save_form form, status_id: '3', conflict_resolution: 'overwrite'
    assert_response :success
    assert_equal 2, @issue.reload.status_id
  end

  test "a clash resolved in the form saves" do
    form = open_form(@issue)
    change_as dlopper, @issue, status_id: 2
    log_user 'jsmith', 'jsmith'
    save_form form, status_id: '2', assigned_to_id: '3'
    assert_redirected_to "/issues/#{@issue.id}"
    assert_equal [2, 3], @issue.reload.then { |i| [i.status_id, i.assigned_to_id] }
  end

  test "overwrite allowed for everyone applies the clashing value" do
    Setting.plugin_redmine_live_issue = { 'overwrite' => 'everyone' }
    form = open_form(@issue)
    change_as dlopper, @issue, status_id: 2
    log_user 'jsmith', 'jsmith'
    save_form form, status_id: '3'
    assert_select 'input[name=conflict_resolution][value=overwrite]'
    save_form form, status_id: '3', conflict_resolution: 'overwrite'
    assert_redirected_to "/issues/#{@issue.id}"
    assert_equal 3, @issue.reload.status_id
  end

  test "the issue page carries what the script needs" do
    log_user 'jsmith', 'jsmith'
    get "/issues/#{@issue.id}"
    assert_response :success
    assert_select "div#live-issue[hidden][data-url=?][data-since=?]", "/issues/#{@issue.id}/live_changes",
                  @issue.last_journal_id.to_s
    assert_select 'script[src*=live_issue]'
  end

  test "changes since the page was drawn: who, what and the new values" do
    since = @issue.last_journal_id
    change_as dlopper, @issue, status_id: 2, assigned_to_id: 3
    log_user 'jsmith', 'jsmith'
    get "/issues/#{@issue.id}/live_changes", params: { since: since }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal 1, json['changes'].size
    assert_equal 'Dave Lopper', json['changes'][0]['user']
    assert_equal %w[Status Assignee].sort, json['changes'][0]['fields'].sort
    values = json['values'].to_h { |v| [v['name'], v['value']] }
    assert_equal '2', values['issue[status_id]']
    assert_equal '3', values['issue[assigned_to_id]']
  end

  test "no changes since the page was drawn" do
    log_user 'jsmith', 'jsmith'
    get "/issues/#{@issue.id}/live_changes", params: { since: @issue.last_journal_id }
    assert_equal [], JSON.parse(response.body)['changes']
  end

  test "an issue the user can't see is not found" do
    log_user 'jsmith', 'jsmith'
    get '/issues/999999/live_changes', params: { since: 1 }
    assert_response :not_found
  end
end
