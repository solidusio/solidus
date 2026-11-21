# frozen_string_literal: true

require "rails_helper"

RSpec.describe "SolidusAdmin::AdjustmentsController", :solidus_admin, type: :request do
  context "with adjustment management restricted to one adjustment" do
    let(:admin_user) { create(:user, spree_roles: [create(:role, name: "adjustment_manager")]) }
    let!(:order) { create(:completed_order_with_totals) }
    let!(:managed_adjustment) { create(:adjustment, order:, adjustable: order, label: "Managed Adjustment") }
    let!(:other_adjustment) { create(:adjustment, order:, adjustable: order, label: "Other Adjustment") }

    before do
      managed_id = managed_adjustment.id
      permission_set = stub_const("ManagedAdjustmentManagement", Class.new(Spree::PermissionSets::Base) {
        define_method(:activate!) do
          can :manage, Spree::Order
          can :manage, Spree::Adjustment, id: managed_id
        end
      })
      Spree::Config.roles.assign_permissions "adjustment_manager", [permission_set]
      allow(SolidusAdmin::Config).to receive(:enable_alpha_features?).and_return(true)
      allow_any_instance_of(SolidusAdmin::BaseController).to receive(:spree_current_user).and_return(admin_user)
    end

    after { Spree::Config.roles.roles.delete("adjustment_manager") }

    it "lists only the managed adjustment" do
      get "/admin/orders/#{order.number}/adjustments"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Managed Adjustment")
      expect(response.body).not_to include("Other Adjustment")
    end
  end
end
