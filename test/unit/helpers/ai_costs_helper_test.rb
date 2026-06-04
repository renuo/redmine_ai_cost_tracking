# frozen_string_literal: true

require_relative "../../test_helper"

class AiCostsHelperTest < ActionView::TestCase
  include AiCostsHelper

  def teardown
    Setting.clear_cache
  end

  def test_format_ai_cost_uses_default_currency
    assert_equal "CHF 12.50", format_ai_cost(1250)
  end

  def test_format_ai_cost_renders_two_decimals_for_round_amounts
    assert_equal "CHF 10.00", format_ai_cost(1000)
    assert_equal "CHF 0.00", format_ai_cost(0)
  end

  def test_format_ai_cost_respects_the_configured_currency
    Setting.plugin_redmine_ai_cost_tracking = { "currency" => "EUR" }

    assert_equal "EUR 9.99", format_ai_cost(999)
  end

  def test_format_ai_cost_falls_back_to_chf_when_currency_blank
    Setting.plugin_redmine_ai_cost_tracking = { "currency" => "" }

    assert_equal "CHF 5.00", format_ai_cost(500)
  end
end
