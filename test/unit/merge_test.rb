require File.expand_path('../test_helper', __dir__)

class MergeTest < ActiveSupport::TestCase
  include LiveIssueTestHelper
  fixtures(*LIVE_ISSUE_FIXTURES)

  setup do
    @issue = Issue.find(1)
    User.current = jsmith
  end

  def form_params(form, **changes)
    attrs = { lock_version: form[:lock_version], status_id: form[:status_id], assigned_to_id: form[:assigned_to_id],
              custom_field_values: form[:cf].dup }
    ActionController::Parameters.new(attrs.merge(changes)).permit!
  end

  def merge(form, attrs)
    m = RedmineLiveIssue::Merge.new(Issue.find(1), attrs, form[:last_journal_id])
    [m.apply, m]
  end

  test "a field only someone else changed is left out of the stale form" do
    form = open_form(@issue)
    change_as dlopper, @issue, status_id: 2
    attrs = form_params(form, assigned_to_id: '3')
    ok, m = merge(form, attrs)
    assert ok
    assert_not attrs.key?(:status_id)
    assert_equal '3', attrs[:assigned_to_id]
    assert_equal Issue.find(1).lock_version.to_s, attrs[:lock_version]
    assert_equal [%w[attr status_id]], m.kept.map(&:key)
  end

  test "both setting the same value is no clash" do
    form = open_form(@issue)
    change_as dlopper, @issue, status_id: 2
    ok, m = merge(form, form_params(form, status_id: '2'))
    assert ok
    assert_empty m.clashes
  end

  test "both changing a field differently is a clash" do
    form = open_form(@issue)
    change_as dlopper, @issue, status_id: 2
    attrs = form_params(form, status_id: '3')
    ok, m = merge(form, attrs)
    assert_not ok
    assert_equal [%w[attr status_id]], m.clashes.map(&:key)
    assert_equal form[:lock_version], attrs[:lock_version], 'stays stale so Redmine shows the conflict'
  end

  test "custom fields merge the same way" do
    form = open_form(@issue)
    change_as dlopper, @issue, custom_field_values: { '2' => 'their text' }
    attrs = form_params(form, assigned_to_id: '3')
    ok, = merge(form, attrs)
    assert ok
    assert_not attrs[:custom_field_values].key?('2')
  end

  test "assigning to me counts as the user's id" do
    form = open_form(@issue)
    change_as dlopper, @issue, assigned_to_id: 2
    ok, = merge(form, form_params(form, assigned_to_id: 'me'))
    assert ok
  end

  test "the original value is found through several changes" do
    form = open_form(@issue)
    change_as dlopper, @issue, status_id: 2
    change_as dlopper, @issue, status_id: 3
    attrs = form_params(form)
    ok, = merge(form, attrs)
    assert ok
    assert_not attrs.key?(:status_id)
  end

  test "no history since the form was opened leaves it to Redmine" do
    form = open_form(@issue)
    Issue.where(id: 1).update_all(lock_version: @issue.lock_version + 1)
    ok, = merge(form, form_params(form))
    assert_not ok
  end
end
