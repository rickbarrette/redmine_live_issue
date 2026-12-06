module RedmineLiveIssue
  # Merges an issue form saved after someone else changed the issue, instead of making the person choose between
  # throwing their changes away and overwriting the other person's.
  #
  # The form carries last_journal_id: the newest history entry when it was opened. The history since then says
  # which fields others changed, and what each was before. For each of those fields the form sent:
  #   - the value from before: this person didn't touch it, so it is left out and the other change stays
  #   - the value it has now: nothing to resolve
  #   - anything else: both changed it. A clash, left for the person to decide (Redmine's conflict page)
  # Without clashes the form is saved against the issue as it is now. Fields nobody else changed, and notes, save
  # as usual.
  #
  # Only status, assignee and the other fields Redmine records in the history can be merged. A change that left
  # no history (rare) can't be told apart, so Redmine's own conflict page handles that save as before.
  class Merge
    Field = Struct.new(:key, :original, :current, :submitted, keyword_init: true) do
      def attr? = key.first == 'attr'
      def name = key.last
    end

    attr_reader :kept, :clashes

    # issue: as saved now. attributes: the form's params[:issue] (changed in place). since: its last_journal_id.
    def initialize(issue, attributes, since, user: User.current)
      @issue = issue
      @attributes = attributes
      @since = since
      @user = user
      @kept = []
      @clashes = []
    end

    # The form is stale: it was opened before the issue's last save
    def self.stale?(issue, attributes)
      attributes.respond_to?(:key?) && attributes[:lock_version].present? &&
        attributes[:lock_version].to_i != issue.lock_version
    end

    # Returns true when the form can be saved without a conflict (attributes now hold the merged form)
    def apply
      journals = @issue.journals_after(@since).includes(:details).to_a
      return false if journals.empty?

      changed_fields(journals).each do |field|
        if same?(field.submitted, field.original)
          remove(field)
          @kept << field
        elsif !same?(field.submitted, field.current)
          @clashes << field
        end
      end
      return false if @clashes.any?

      @attributes[:lock_version] = @issue.lock_version.to_s
      true
    end

    private

    # The fields others changed since the form was opened that the form also sends, with their value from before
    # and now. Reading the history backwards from now gives each field's value when the form was opened.
    def changed_fields(journals)
      fields = {}
      journals.flat_map(&:details).each do |detail|
        key = [detail.property, detail.prop_key.to_s]
        next unless %w[attr cf].include?(detail.property) && !fields.key?(key)
        next unless submitted?(key)

        fields[key] = Field.new(key: key, current: current_value(key), submitted: submitted_value(key))
      end
      fields.each_value do |field|
        field.original = original_value(field, journals)
      end
      fields.values
    end

    def original_value(field, journals)
      details = journals.flat_map(&:details).select { |d| [d.property, d.prop_key.to_s] == field.key }
      if field.current.is_a?(Array)
        # Multiple values: each detail adds (value) or removes (old_value) one of them
        values = field.current.dup
        details.reverse_each do |d|
          values.delete(d.value) if d.value.present?
          values << d.old_value if d.old_value.present?
        end
        values
      else
        details.first.old_value
      end
    end

    def submitted?(key)
      if key.first == 'attr'
        @attributes.key?(key.last)
      else
        values = @attributes[:custom_field_values]
        values.respond_to?(:key?) && values.key?(key.last)
      end
    end

    def submitted_value(key)
      value = key.first == 'attr' ? @attributes[key.last] : @attributes[:custom_field_values][key.last]
      value = @user.id.to_s if key == %w[attr assigned_to_id] && value == 'me'
      value
    end

    def current_value(key)
      if key.first == 'attr'
        @issue.read_attribute(key.last)
      else
        field = CustomField.find_by(id: key.last)
        value = @issue.custom_field_value(field) if field
        field&.multiple? ? Array(value) : value
      end
    end

    def remove(field)
      if field.attr?
        @attributes.delete(field.name)
      else
        @attributes[:custom_field_values].delete(field.name)
      end
    end

    def same?(a, b)
      a = normalize(a)
      b = normalize(b)
      return a == b if a.is_a?(Array) || b.is_a?(Array)

      numeric = /\A-?\d+(\.\d+)?\z/
      return a.to_f == b.to_f if a.match?(numeric) && b.match?(numeric)

      a == b
    end

    # Values as the form sends them: text, '__none__' for "none", line endings from the browser
    def normalize(value)
      if value.is_a?(Array) || value.respond_to?(:to_ary)
        return value.to_a.map { |v| normalize(v) }.reject(&:empty?).sort
      end

      value = value.to_s
      value = '' if value == '__none__'
      value.gsub("\r\n", "\n").strip
    end
  end
end
