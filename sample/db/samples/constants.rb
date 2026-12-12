# frozen_string_literal: true

module SolidusSample
  COMPLETE_ORDER_NUMBER = "R123456789"
  RETURNED_ORDER_NUMBER = "R987654321"

  CREDIT_CARD = {cc_type: "visa", last_digits: "1111", name: "Sean Schofield"}.freeze
  CREDIT_CARD_DETAILS = {
    month: 12,
    year: 2.years.from_now.year,
    gateway_customer_profile_id: "BGS-1234"
  }.freeze
end
