# frozen_string_literal: true

require "spec_helper"

RSpec.describe "SolidusAdmin::ProductVariantsController", type: :request do
  let(:admin_user) { create(:admin_user) }
  let!(:product) { create(:product) }
  let!(:variant) { create(:variant, product:) }
  let!(:variant2) { create(:variant, product:) }

  before do
    allow_any_instance_of(SolidusAdmin::BaseController)
      .to receive(:spree_current_user)
      .and_return(admin_user)
  end

  describe "GET /new" do
    it "renders the new variant modal" do
      get solidus_admin.new_product_variant_path(product)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("New variant")
    end
  end

  describe "POST /create" do
    let(:option_value) { create(:option_value) }
    let!(:stock_location) { create(:stock_location) }
    let(:params) do
      {
        variant: {sku: "NEW-SKU", track_inventory: "1", option_value_ids: [option_value.id]},
        price: {amount: "12.34", country_iso: "US"},
        stock_quantities: {stock_location.id => "5"},
        backorderable: "1"
      }
    end

    it "creates a variant with its price and stock" do
      expect {
        post solidus_admin.product_variants_path(product), params: params
      }.to change { product.variants.count }.by(1)

      created = product.variants.find_by(sku: "NEW-SKU")
      expect(created.option_values).to eq([option_value])
      expect(created.prices.find_by(country_iso: "US").amount).to eq(12.34)
      stock_item = created.stock_items.find_by(stock_location:)
      expect(stock_item.count_on_hand).to eq(5)
      expect(stock_item.stock_movements.pluck(:quantity, :originator_id)).to eq([[5, admin_user.id]])
      expect(stock_item).to be_backorderable
    end

    it "redirects to the product show page with a notice" do
      post solidus_admin.product_variants_path(product), params: params

      expect(response).to redirect_to(solidus_admin.product_path(product))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq "Variant was successfully created."
    end

    it "renders errors when the variant is invalid" do
      create(:variant, sku: "NEW-SKU")

      expect {
        post solidus_admin.product_variants_path(product), params: params
      }.not_to change { product.variants.count }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("has already been taken")
      expect(response.body).to include('name="price[amount]"')
      expect(response.body).to include('value="12.34"')
    end
  end

  describe "GET /edit" do
    it "renders the edit variant modal" do
      get solidus_admin.edit_product_variant_path(product, variant)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Edit variant")
    end
  end

  describe "PATCH /update" do
    let!(:stock_location) { create(:stock_location) }

    it "updates the variant and its stock" do
      patch solidus_admin.product_variant_path(product, variant), params: {
        variant: {sku: "UPDATED"},
        price: {amount: "20"},
        stock_quantities: {stock_location.id => "7"},
        backorderable: "1"
      }

      variant.reload
      expect(variant.sku).to eq("UPDATED")
      expect(variant.price).to eq(20)
      stock_item = variant.stock_items.find_by(stock_location:)
      expect(stock_item.count_on_hand).to eq(7)
      expect(stock_item.stock_movements.pluck(:quantity, :originator_id)).to eq([[7, admin_user.id]])
      expect(stock_item).to be_backorderable
      expect(response).to redirect_to(solidus_admin.product_path(product))
    end

    it "renders errors when the variant is invalid" do
      create(:variant, sku: "TAKEN")

      patch solidus_admin.product_variant_path(product, variant), params: {variant: {sku: "TAKEN"}}

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("has already been taken")
      expect(variant.reload.sku).not_to eq("TAKEN")
    end
  end

  describe "DELETE /destroy" do
    it "destroys all selected variants" do
      expect {
        delete solidus_admin.product_variants_path(product), params: {id: [variant.id, variant2.id]}
      }.to change { product.variants.count }.by(-2)
    end

    it "does not destroy variants of other products" do
      other_variant = create(:variant)

      delete solidus_admin.product_variants_path(product), params: {id: [other_variant.id]}

      expect(other_variant.reload).not_to be_deleted
    end

    it "redirects to the product show page with a notice" do
      delete solidus_admin.product_variants_path(product), params: {id: [variant.id]}

      expect(response).to redirect_to(solidus_admin.product_path(product))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq "One variant was successfully deleted."
    end
  end
end
