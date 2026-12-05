# frozen_string_literal: true

require "spec_helper"
require "solidus_admin/testing_support/shared_examples/crud_resource_requests"

RSpec.describe "SolidusAdmin::ShippingCategoriesController", type: :request do
  include_examples "CRUD resource requests", "shipping_category" do
    let(:resource_class) { Spree::ShippingCategory }
    let(:valid_attributes) { {name: "Express"} }
    let(:invalid_attributes) { {name: ""} }
  end

  it "reports a refused deletion while removing eligible shipping categories" do
    used = create(:shipping_category)
    unused = create(:shipping_category)
    create(:product, shipping_category: used)

    delete resources_path, params: {id: [used.id, unused.id]}

    expect(response).to redirect_to(resources_path)
    expect(Spree::ShippingCategory.exists?(used.id)).to be(true)
    expect(Spree::ShippingCategory.exists?(unused.id)).to be(false)
    follow_redirect!
    expect(response.body).to include(
      "#{Spree::ShippingCategory.model_name.human} ##{used.id}",
      "Cannot delete record because dependent products exist"
    )
    expect(response.body).not_to include("Shipping categories were successfully removed.")
  end
end
