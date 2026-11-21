# frozen_string_literal: true

require "rails_helper"

RSpec.describe "SolidusAdmin::PromotionsController", :solidus_admin, type: :request do
  context "with promotion management restricted to one promotion" do
    let(:admin_user) { create(:user, spree_roles: [create(:role, name: "promotion_manager")]) }
    let!(:managed_promotion) { create(:promotion, name: "Managed Promotion") }
    let!(:other_promotion) { create(:promotion, name: "Other Promotion") }

    before do
      managed_id = managed_promotion.id
      permission_set = stub_const("ManagedPromotionManagement", Class.new(Spree::PermissionSets::Base) {
        define_method(:activate!) { can :manage, Spree::Promotion, id: managed_id }
      })
      Spree::Config.roles.assign_permissions "promotion_manager", [permission_set]
      allow_any_instance_of(SolidusAdmin::BaseController).to receive(:spree_current_user).and_return(admin_user)
    end

    after { Spree::Config.roles.roles.delete("promotion_manager") }

    it "lists only the managed promotion" do
      get "/admin/promotions", params: { q: { scope: "all" } }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Managed Promotion")
      expect(response.body).not_to include("Other Promotion")
    end

    it "deletes the managed promotion" do
      expect {
        delete "/admin/promotions", params: { id: [managed_promotion.id] }
      }.to change(Spree::Promotion, :count).by(-1)
    end

    it "forbids deleting another promotion" do
      expect {
        delete "/admin/promotions", params: { id: [managed_promotion.id, other_promotion.id] }
      }.not_to change(Spree::Promotion, :count)

      expect(response).to have_http_status(:forbidden)
    end
  end
end
