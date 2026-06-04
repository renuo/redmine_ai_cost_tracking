# frozen_string_literal: true

# An AI cost is a cost booked by an AI agent against an issue (or directly a project).
# It deliberately mirrors TimeEntry: many bookings roll up into a total shown on the issue,
# and each booking is drillable in the AI costs list.
#
# The monetary amount is stored as an integer in the currency's smallest unit (cents) to avoid
# floating point issues. The +amount+ accessor exposes it as a decimal for the human form only;
# the API works exclusively with +amount_cents+ as an integer.
class AiCost < ApplicationRecord
  include Redmine::SafeAttributes

  belongs_to :project
  belongs_to :issue, optional: true
  belongs_to :user
  belongs_to :author, class_name: "User"

  validates_presence_of :author_id, :user_id, :project_id, :amount_cents, :spent_on
  validates_numericality_of :amount_cents, only_integer: true, greater_than: 0, message: :invalid
  validates_length_of :comments, maximum: 1024, allow_nil: true
  validates :spent_on, date: true

  before_validation :set_project_if_nil
  before_validation :set_author_if_nil
  validate :validate_ai_cost

  scope :visible, (lambda do |*args|
    joins(:project).where(AiCost.visible_condition(args.shift || User.current, *args))
  end)
  scope :on_issue, (lambda do |issue|
    joins(:issue).where(
      "#{Issue.table_name}.root_id = #{issue.root_id}" \
      " AND #{Issue.table_name}.lft >= #{issue.lft}" \
      " AND #{Issue.table_name}.rgt <= #{issue.rgt}"
    )
  end)
  scope :left_join_issue, (lambda do
    joins(
      "LEFT OUTER JOIN #{Issue.table_name}" \
      " ON #{Issue.table_name}.id = #{AiCost.table_name}.issue_id" \
      " AND (#{Issue.visible_condition(User.current)})"
    )
  end)

  safe_attributes "user_id", "amount", "amount_cents", "comments",
                  "project_id", "issue_id", "spent_on"

  # Returns a SQL conditions string used to find all AI costs visible by the specified user.
  def self.visible_condition(user, options = {})
    Project.allowed_to_condition(user, :view_ai_costs, options)
  end

  def visible?(user = nil)
    (user || User.current).allowed_to?(:view_ai_costs, project)
  end

  def initialize(attributes = nil, *args)
    super
    self.spent_on ||= User.current.today if new_record?
  end

  # Decimal amount in the main currency unit (e.g. 12.50 for 1250 cents).
  def amount
    amount_cents && (amount_cents / 100.0)
  end

  # Accepts a decimal amount (string or number) and stores it as integer cents.
  def amount=(value)
    self.amount_cents = value.blank? ? nil : (value.to_s.tr(",", ".").to_f * 100).round
  end

  # Keeps the tyear/tmonth/tweek aggregation columns in sync, like TimeEntry does.
  def spent_on=(date)
    super
    self.tyear = spent_on ? spent_on.year : nil
    self.tmonth = spent_on ? spent_on.month : nil
    self.tweek = spent_on ? Date.civil(spent_on.year, spent_on.month, spent_on.day).cweek : nil
  end

  def set_project_if_nil
    self.project = issue.project if issue && project.nil?
  end

  def set_author_if_nil
    self.author = User.current if author.nil?
  end

  def validate_ai_cost
    errors.add :project_id, :invalid if project.nil?
    errors.add :issue_id, :invalid if (issue_id && !issue) || (issue && project != issue.project)
  end

  def editable_by?(usr)
    usr.allowed_to?(:edit_ai_costs, project) ||
      (author == usr && usr.allowed_to?(:edit_own_ai_costs, project))
  end
end
