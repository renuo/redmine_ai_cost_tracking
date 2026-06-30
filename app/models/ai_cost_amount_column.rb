# frozen_string_literal: true

# Query column for the booked amount. The underlying value is kept in cents so the patched
# QueriesHelper (see QueriesHelperPatch) can render it as a formatted amount everywhere it appears
# (cells, totals, per-group subtotals, CSV) — the same way core treats the :hours column.
#
# It lives in its own file (rather than inside AiCostQuery) so Zeitwerk can autoload the constant
# wherever it is referenced — e.g. the patched column_value on pages that never load AiCostQuery.
class AiCostAmountColumn < QueryColumn
  def value_object(object)
    object.amount_cents
  end
end
