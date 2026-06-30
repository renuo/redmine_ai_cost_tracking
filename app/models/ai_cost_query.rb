# frozen_string_literal: true

# Mirrors TimeEntryQuery so AI costs get the full Details view: filters, sortable/groupable
# columns, totals and saved queries.
class AiCostQuery < Query
  self.queried_class = AiCost
  self.view_permission = :view_ai_costs

  self.available_columns = [
    QueryColumn.new(:project, sortable: "#{Project.table_name}.name", groupable: true),
    QueryColumn.new(:spent_on, sortable: ["#{AiCost.table_name}.spent_on", "#{AiCost.table_name}.created_at"], default_order: "desc", groupable: true),
    QueryColumn.new(:tweek, sortable: ["#{AiCost.table_name}.tyear", "#{AiCost.table_name}.tweek"], caption: :label_week),
    QueryColumn.new(:author, sortable: ->{ User.fields_for_order_statement }),
    QueryColumn.new(:user, sortable: ->{ User.fields_for_order_statement }, groupable: true),
    QueryColumn.new(:issue, sortable: "#{Issue.table_name}.id", groupable: true),
    QueryAssociationColumn.new(:issue, :tracker, caption: :field_tracker, sortable: "#{Tracker.table_name}.position"),
    QueryAssociationColumn.new(:issue, :status, caption: :field_status, sortable: "#{IssueStatus.table_name}.position"),
    QueryAssociationColumn.new(:issue, :category, caption: :field_category, sortable: "#{IssueCategory.table_name}.name"),
    QueryAssociationColumn.new(:issue, :fixed_version, caption: :field_fixed_version, sortable: Version.fields_for_order_statement),
    QueryColumn.new(:comments),
    AiCostAmountColumn.new(:amount, sortable: "#{AiCost.table_name}.amount_cents", totalable: true)
  ]

  def initialize(attributes = nil, *args)
    super(attributes)
    self.filters ||= { "spent_on" => { operator: "*", values: [] } }
  end

  def initialize_available_filters
    add_available_filter "spent_on", type: :date_past
    add_available_filter("project_id", type: :list, values: -> { project_values }) if project.nil?
    if project && !project.leaf?
      add_available_filter("subproject_id", type: :list_subprojects, values: -> { subproject_values })
    end
    add_available_filter("issue_id", type: :tree, label: :label_issue)
    add_available_filter("issue.tracker_id", type: :list,
                                             name: l("label_attribute_of_issue", name: l(:field_tracker)),
                                             values: -> { trackers.map { |t| [t.name, t.id.to_s] } })
    add_available_filter("issue.status_id", type: :list,
                                            name: l("label_attribute_of_issue", name: l(:field_status)),
                                            values: -> { issue_statuses_values })
    add_available_filter("issue.fixed_version_id", type: :list,
                                                   name: l("label_attribute_of_issue", name: l(:field_fixed_version)),
                                                   values: -> { fixed_version_values })
    add_available_filter("user_id", type: :list_optional, values: -> { author_values })
    add_available_filter("author_id", type: :list_optional, values: -> { author_values })
    add_available_filter("project.status", type: :list,
                                           name: l(:label_attribute_of_project, name: l(:field_status)),
                                           values: -> { project_statuses_values }) if project.nil? || !project.leaf?
    add_available_filter "comments", type: :text
    add_available_filter "amount", type: :integer

    add_associations_custom_fields_filters :project
    add_custom_fields_filters(issue_custom_fields, :issue)
    add_associations_custom_fields_filters :user
  end

  def available_columns
    return @available_columns if @available_columns

    @available_columns = self.class.available_columns.dup
    @available_columns += issue_custom_fields.visible.map { |cf| QueryAssociationCustomFieldColumn.new(:issue, cf, totalable: false) }
    @available_columns += project_custom_fields.visible.map { |cf| QueryAssociationCustomFieldColumn.new(:project, cf) }
    @available_columns
  end

  def default_columns_names
    columns = %i[spent_on user issue comments amount]
    project.present? ? columns : [:project] + columns
  end

  def default_totalable_names
    [:amount]
  end

  def default_sort_criteria
    [["spent_on", "desc"]]
  end

  # If a filter against a single issue is set, returns its id, otherwise nil.
  def filtered_issue_id
    Regexp.last_match(1) if value_for("issue_id").to_s =~ /\A(\d+)\z/
  end

  def base_scope
    AiCost.visible
          .joins(:project, :user)
          .left_join_issue
          .where(statement)
  end

  def results_scope(options = {})
    order_option = [group_by_sort_order, (options[:order] || sort_clause)].flatten.reject(&:blank?)
    order_option << "#{AiCost.table_name}.id ASC"
    base_scope.order(order_option).joins(joins_for_order_statement(order_option.join(",")))
  end

  # Total booked amount in cents (the patched QueriesHelper renders it as a formatted amount).
  def total_for_amount(scope)
    map_total(scope.sum(:amount_cents)) { |t| t.to_i }
  end

  def sql_for_issue_id_field(_field, operator, value)
    case operator
    when "="
      "#{AiCost.table_name}.issue_id = #{value.first.to_i}"
    when "~"
      issue = Issue.where(id: value.first.to_i).first
      if issue && (issue_ids = issue.self_and_descendants.pluck(:id)).any?
        "#{AiCost.table_name}.issue_id IN (#{issue_ids.join(',')})"
      else
        "1=0"
      end
    when "!*"
      "#{AiCost.table_name}.issue_id IS NULL"
    when "*"
      "#{AiCost.table_name}.issue_id IS NOT NULL"
    end
  end

  def sql_for_issue_fixed_version_id_field(_field, operator, value)
    issue_ids = Issue.where(fixed_version_id: value.map(&:to_i)).pluck(:id)
    case operator
    when "="
      issue_ids.any? ? "#{AiCost.table_name}.issue_id IN (#{issue_ids.join(',')})" : "1=0"
    when "!"
      issue_ids.any? ? "#{AiCost.table_name}.issue_id NOT IN (#{issue_ids.join(',')})" : "1=1"
    end
  end

  def sql_for_issue_tracker_id_field(_field, operator, value)
    sql_for_field("tracker_id", operator, value, Issue.table_name, "tracker_id")
  end

  def sql_for_issue_status_id_field(_field, operator, value)
    sql_for_field("status_id", operator, value, Issue.table_name, "status_id")
  end

  def sql_for_project_status_field(field, operator, value, _options = {})
    sql_for_field(field, operator, value, Project.table_name, "status")
  end

  def joins_for_order_statement(order_options)
    joins = [super]
    if order_options
      joins << "LEFT OUTER JOIN #{IssueStatus.table_name} ON #{IssueStatus.table_name}.id = #{Issue.table_name}.status_id" if order_options.include?("issue_statuses")
      joins << "LEFT OUTER JOIN #{Tracker.table_name} ON #{Tracker.table_name}.id = #{Issue.table_name}.tracker_id" if order_options.include?("trackers")
      joins << "LEFT OUTER JOIN #{IssueCategory.table_name} ON #{IssueCategory.table_name}.id = #{Issue.table_name}.category_id" if order_options.include?("issue_categories")
      joins << "LEFT OUTER JOIN #{Version.table_name} ON #{Version.table_name}.id = #{Issue.table_name}.fixed_version_id" if order_options.include?("versions")
    end
    joins.compact!
    joins.any? ? joins.join(" ") : nil
  end
end
