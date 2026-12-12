# frozen_string_literal: true

require "spec_helper"

describe "Load samples" do
  it "doesn't raise any error" do
    expect {
      Spree::Core::Engine.load_seed
      SpreeSample::Engine.load_samples
    }.to output.to_stdout
  end

  it "creates an in progress order with a payment in each state" do
    unload_seed_files!
    unload_sample_files!
    Spree::Core::Engine.load_seed
    SpreeSample::Engine.load_samples

    order = Spree::Order.find_by!(email: "payments-all-states@example.com")

    expect(order).not_to be_completed
    expect(order.payments.map(&:state)).to match_array(
      %w[checkout processing pending completed completed failed void invalid]
    )

    completed = order.payments.select(&:completed?)
    expect(completed.map(&:amount)).to all(be_positive.and(be < order.total))
    expect(completed.sum(&:amount)).to be < order.total
  end

  it "creates complete orders that are paid, have a balance due, and are owed credit" do
    unload_seed_files!
    unload_sample_files!
    Spree::Core::Engine.load_seed
    SpreeSample::Engine.load_samples

    {
      "payments-balance-due@example.com" => "balance_due",
      "payments-paid@example.com" => "paid",
      "payments-credit-owed@example.com" => "credit_owed"
    }.each do |email, payment_state|
      order = Spree::Order.find_by!(email:)

      expect(order).to be_completed
      expect(order.payment_state).to eq(payment_state)
      expect(order.payment_total).to be_positive
    end
  end

  it "doesn't change any Spree model counts when run a second time" do
    # other examples in this run (or this same example, on a re-run) may have already
    # `require`d these seed/sample files, which would make loading them a no-op against our
    # freshly truncated database
    unload_seed_files!
    unload_sample_files!
    Spree::Core::Engine.load_seed
    SpreeSample::Engine.load_samples

    Rails.application.eager_load!
    spree_models = ActiveRecord::Base.descendants.select do |model|
      model.name&.start_with?("Spree::") && !model.abstract_class? && model.table_exists?
    end
    counts_before = spree_models.index_with(&:count)

    unload_sample_files!
    SpreeSample::Engine.load_samples
    counts_after = spree_models.index_with(&:count)

    expect(counts_after).to eq(counts_before)
  end

  # bypasses the `$LOADED_FEATURES` require-guard in Spree::Sample.load_sample so the sample
  # files actually re-run, simulating a second `rake spree_sample:load` process invocation
  def unload_sample_files!
    samples_dir = Spree::Sample.send(:samples_path)
    Dir[samples_dir.join("*.rb")].each do |path|
      next if File.basename(path) == "constants.rb"

      $LOADED_FEATURES.delete(File.expand_path(path))
    end
  end

  # `core/db/seeds.rb` requires each seed file with `require_relative`, so once another example
  # (or a prior run within this process) has loaded them, `Spree::Core::Engine.load_seed` becomes
  # a no-op even against a freshly truncated database
  def unload_seed_files!
    $LOADED_FEATURES.reject! { |path| path.include?("db/default/spree/") }
  end
end
