# frozen_string_literal: true

require_relative "constants"

# create payments based on the order totals
method = Spree::PaymentMethod::BogusCreditCard.find_by!(name: "Credit Card", active: true)

# This table was previously called spree_creditcards, and older migrations
# reference it as such. Make it explicit here that this table has been renamed.
Spree::CreditCard.table_name = "spree_credit_cards"

creditcard = Spree::CreditCard
  .create_with(SolidusSample::CREDIT_CARD_DETAILS)
  .find_or_create_by!(SolidusSample::CREDIT_CARD)

Spree::Order.all.each_with_index do |order, _index|
  order.recalculate
  payment = order.payments.find_or_create_by!(payment_method: method) do |p|
    p.amount = order.total
    p.source = creditcard.clone
  end
  payment.update_columns(state: "pending", response_code: "12345") if payment.previously_new_record?
end
