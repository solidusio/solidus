# frozen_string_literal: true

require_relative "constants"

Spree::Sample.load_sample("addresses")
Spree::Sample.load_sample("stores")

payment_method = Spree::PaymentMethod::Check.first!
store = Spree::Store.first!

orders = []

orders << Spree::Order.find_or_create_by!(number: SolidusSample::COMPLETE_ORDER_NUMBER) do |order|
  order.email = "spree@example.com"
  order.item_total = 150.95
  order.adjustment_total = 150.95
  order.total = 301.90
  order.ship_address = Spree::Address.first
  order.bill_address = Spree::Address.last
end

orders << Spree::Order.find_or_create_by!(number: SolidusSample::RETURNED_ORDER_NUMBER) do |order|
  order.email = "spree@example.com"
  order.item_total = 15.95
  order.adjustment_total = 15.95
  order.total = 31.90
  order.ship_address = Spree::Address.first
  order.bill_address = Spree::Address.last
end

orders[0].line_items.find_or_create_by!(
  variant: Spree::Product.find_by!(name: "Solidus Water Bottle").master
) do |line_item|
  line_item.quantity = 1
  line_item.price = 15.99
end

orders[1].line_items.find_or_create_by!(
  variant: Spree::Product.find_by!(name: "Solidus cap").master
) do |line_item|
  line_item.quantity = 1
  line_item.price = 22.99
end

orders.each do |order|
  order.payments.find_or_create_by!(payment_method:)
  order.update(store:)

  unless order.completed?
    order.next! until order.can_complete?
    order.complete!
  end
end

credit_card_method = Spree::PaymentMethod::BogusCreditCard.find_by!(
  name: "Credit Card", active: true
)
credit_card = Spree::CreditCard
  .create_with(SolidusSample::CREDIT_CARD_DETAILS)
  .find_or_create_by!(SolidusSample::CREDIT_CARD)

build_order = lambda do |email|
  order = Spree::Order.find_or_create_by!(email:) do |new_order|
    new_order.store = store
    new_order.ship_address = Spree::Address.first
    new_order.bill_address = Spree::Address.last
  end

  order.line_items.find_or_create_by!(
    variant: Spree::Product.find_by!(name: "Solidus Water Bottle").master
  ) do |line_item|
    line_item.quantity = 2
    line_item.price = 15.99
  end

  order
end

complete_checkout = lambda do |order|
  order.next! until order.payment?

  payment = order.payments.create!(
    amount: order.total,
    payment_method: credit_card_method,
    source: credit_card.clone
  )

  order.next! until order.can_complete?
  order.complete!
  payment.reload
end

payment_states_order = build_order.call("payments-all-states@example.com")
balance_due_order = build_order.call("payments-balance-due@example.com")
paid_order = build_order.call("payments-paid@example.com")
credit_owed_order = build_order.call("payments-credit-owed@example.com")

payment_states_order.next! until payment_states_order.payment?

unless payment_states_order.payments.exists?
  partial_amount = (payment_states_order.total / 4).round(2)

  [
    ["processing", payment_states_order.total],
    ["pending", payment_states_order.total],
    ["completed", partial_amount],
    ["completed", partial_amount],
    ["failed", payment_states_order.total],
    ["void", payment_states_order.total],
    ["invalid", payment_states_order.total],
    ["checkout", payment_states_order.total]
  ].each do |state, amount|
    payment_states_order.payments.create!(
      state:,
      amount:,
      payment_method: credit_card_method,
      source: credit_card.clone,
      response_code: ("12345" unless state == "checkout")
    )
  end
end

unless balance_due_order.completed?
  complete_checkout.call(balance_due_order).capture!(
    ::Money.from_amount(balance_due_order.total / 4, balance_due_order.currency).cents
  )
end

complete_checkout.call(paid_order).capture! unless paid_order.completed?

unless credit_owed_order.completed?
  complete_checkout.call(credit_owed_order).capture!

  credit_owed_order.payments.create!(
    state: "completed",
    amount: 10,
    payment_method: credit_card_method,
    source: credit_card.clone,
    response_code: "12345"
  )
end
