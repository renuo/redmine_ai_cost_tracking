# frozen_string_literal: true

require_relative "../../test_helper"

class AiCostsHelperTest < ActionView::TestCase
  include AiCostsHelper

  def test_format_ai_cost_renders_amount_without_currency_symbol
    assert_equal "12.50", format_ai_cost(1250)
  end

  def test_format_ai_cost_renders_two_decimals_for_round_amounts
    assert_equal "10.00", format_ai_cost(1000)
    assert_equal "0.00", format_ai_cost(0)
  end
end
