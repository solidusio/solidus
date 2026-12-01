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
