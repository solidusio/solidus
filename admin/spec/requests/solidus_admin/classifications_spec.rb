# frozen_string_literal: true

require "spec_helper"

RSpec.describe "SolidusAdmin::ClassificationsController", type: :request do
  let(:taxon) { create(:taxon) }
  let!(:first) { create(:product, taxons: [taxon]).classifications.first }
  let!(:second) { create(:product, taxons: [taxon]).classifications.first }

  before do
    allow_any_instance_of(SolidusAdmin::BaseController)
      .to receive(:spree_current_user).and_return(create(:admin_user))
  end

  describe "PATCH /move" do
    it "updates the product's position within the taxon" do
      patch solidus_admin.move_classification_path(second, format: :js), params: {position: 1}

      expect(response).to have_http_status(:no_content)
      expect(taxon.reload.products).to eq([second.product, first.product])
    end
  end
end
