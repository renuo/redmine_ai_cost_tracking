# frozen_string_literal: true

module AiCostsHelper
  # Formats an integer amount in cents as a currency string, e.g. 1250 => "CHF 12.50".
  def format_ai_cost(cents)
    currency = Setting.plugin_redmine_ai_cost_tracking["currency"].presence || "CHF"
    "#{currency} #{format('%.2f', (cents.to_i / 100.0))}"
  end

  # --- Report helpers (mirroring TimelogHelper's select_hours/sum_hours) -------------------

  def select_ai_cost_rows(data, criteria, value)
    if value.to_s.empty?
      data.select { |row| row[criteria].blank? }
    else
      data.select { |row| row[criteria].to_s == value.to_s }
    end
  end

  def sum_ai_cost_cents(data)
    data.sum { |row| row["amount_cents"].to_i }
  end

  def ai_cost_report_to_csv(report)
    Redmine::Export::CSV.generate(encoding: params[:encoding], field_separator: params[:field_separator]) do |csv|
      headers = report.criteria.map { |c| l_or_humanize(report.available_criteria[c][:label]) }
      headers += report.periods
      headers << l(:label_total)
      csv << headers

      ai_cost_report_criteria_to_csv(csv, report, report.criteria, report.amounts)

      row = [l(:label_total)] + [""] * (report.criteria.size - 1)
      total = 0
      report.periods.each do |period|
        sum = sum_ai_cost_cents(select_ai_cost_rows(report.amounts, report.columns, period.to_s))
        total += sum
        row << (sum.positive? ? format_ai_cost(sum) : "")
      end
      row << format_ai_cost(total)
      csv << row
    end
  end

  def ai_cost_report_criteria_to_csv(csv, report, criteria, amounts, level = 0)
    amounts.collect { |a| a[criteria[level]].to_s }.uniq.each do |value|
      rows_for_value = select_ai_cost_rows(amounts, criteria[level], value)
      next if rows_for_value.empty?

      row = [""] * level
      row << format_criteria_value(report.available_criteria[criteria[level]], value, false)
      row += [""] * (criteria.length - level - 1)
      total = 0
      report.periods.each do |period|
        sum = sum_ai_cost_cents(select_ai_cost_rows(rows_for_value, report.columns, period.to_s))
        total += sum
        row << (sum.positive? ? format_ai_cost(sum) : "")
      end
      row << format_ai_cost(total)
      csv << row

      ai_cost_report_criteria_to_csv(csv, report, criteria, rows_for_value, level + 1) if criteria.length > level + 1
    end
  end
end
