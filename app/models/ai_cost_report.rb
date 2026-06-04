# frozen_string_literal: true

# Pivot report for AI costs, mirroring Redmine::Helpers::TimeReport. Aggregates booked amounts
# (in cents) by up to three criteria across year/month/week/day periods. Estimations and
# total-spent-time (hours-only concepts) are intentionally omitted.
class AiCostReport
  attr_reader :criteria, :columns, :amounts, :total_amount, :periods

  def initialize(project, criteria, columns, scope)
    @project = project

    @criteria = (criteria || []).select { |c| available_criteria.key?(c) }
    @criteria.uniq!
    @criteria = @criteria[0, 3]

    @columns = (columns && %w[year month week day].include?(columns)) ? columns : "month"
    @scope = scope

    run
  end

  def available_criteria
    @available_criteria || load_available_criteria
  end

  private

  def run
    return if @criteria.empty?

    time_columns = %w[tyear tmonth tweek spent_on]
    @amounts = []
    @scope.reorder(nil)
          .group(@criteria.map { |c| @available_criteria[c][:sql] } + time_columns)
          .joins(@criteria.filter_map { |c| @available_criteria[c][:joins] })
          .sum(:amount_cents).each do |hash, amount_cents|
      row = { "amount_cents" => amount_cents }
      (@criteria + time_columns).each_with_index { |name, i| row[name] = hash[i] }
      @amounts << row
    end

    @amounts.each do |row|
      case @columns
      when "year"  then row["year"] = row["tyear"]
      when "month" then row["month"] = "#{row['tyear']}-#{row['tmonth']}"
      when "week"  then row["week"] = "#{row['spent_on'].cwyear}-#{row['tweek']}"
      when "day"   then row["day"] = row["spent_on"].to_s
      end
    end

    min = @amounts.pluck("spent_on").min
    @from = min ? min.to_date : User.current.today
    max = @amounts.pluck("spent_on").max
    @to = max ? max.to_date : User.current.today

    @total_amount = @amounts.sum { |r| r["amount_cents"].to_i }

    build_periods
  end

  def build_periods
    @periods = []
    date_from = @from.to_time
    while date_from <= @to.to_time && @periods.length < 100
      case @columns
      when "year"
        @periods << date_from.year.to_s
        date_from = (date_from + 1.year).at_beginning_of_year
      when "month"
        @periods << "#{date_from.year}-#{date_from.month}"
        date_from = (date_from + 1.month).at_beginning_of_month
      when "week"
        @periods << "#{date_from.to_date.cwyear}-#{date_from.to_date.cweek}"
        date_from = (date_from + 7.days).at_beginning_of_week
      when "day"
        @periods << date_from.to_date.to_s
        date_from += 1.day
      end
    end
  end

  def load_available_criteria
    @available_criteria = {
      "project" => { sql: "#{AiCost.table_name}.project_id", klass: Project, label: :label_project },
      "status" => { sql: "#{Issue.table_name}.status_id", klass: IssueStatus, label: :field_status },
      "version" => { sql: "#{Issue.table_name}.fixed_version_id", klass: ::Version, label: :label_version },
      "category" => { sql: "#{Issue.table_name}.category_id", klass: IssueCategory, label: :field_category },
      "user" => { sql: "#{AiCost.table_name}.user_id", klass: User, label: :label_user },
      "author" => { sql: "#{AiCost.table_name}.author_id", klass: User, label: :field_author },
      "tracker" => { sql: "#{Issue.table_name}.tracker_id", klass: Tracker, label: :label_tracker },
      "issue" => { sql: "#{AiCost.table_name}.issue_id", klass: Issue, label: :label_issue }
    }
  end
end
