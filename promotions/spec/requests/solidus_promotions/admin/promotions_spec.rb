# frozen_string_literal: true

require "rails_helper"

RSpec.describe "SolidusPromotions::PromotionsController", :solidus_admin, type: :request do
  context "with promotion management restricted to one promotion" do
    let(:admin_user) { create(:user, spree_roles: [create(:role, name: "promotion_manager")]) }
    let!(:managed_promotion) { create(:solidus_promotion, name: "Managed Promotion") }
    let!(:other_promotion) { create(:solidus_promotion, name: "Other Promotion") }

    before do
      managed_id = managed_promotion.id
      permission_set = stub_const("ManagedPromotionManagement", Class.new(Spree::PermissionSets::Base) {
        define_method(:activate!) { can :manage, SolidusPromotions::Promotion, id: managed_id }
      })
      Spree::Config.roles.assign_permissions "promotion_manager", [permission_set]
      allow_any_instance_of(SolidusAdmin::BaseController).to receive(:spree_current_user).and_return(admin_user)
    end

    after { Spree::Config.roles.roles.delete("promotion_manager") }

    it "lists only the managed promotion" do
      get "/admin/solidus/promotions", params: {q: {scope: "all"}}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Managed Promotion")
      expect(response.body).not_to include("Other Promotion")
    end

    it "deletes the managed promotion" do
      expect {
        delete "/admin/solidus/promotions", params: {id: [managed_promotion.id]}
      }.to change(SolidusPromotions::Promotion, :count).by(-1)
    end

    it "forbids deleting another promotion" do
      expect {
        delete "/admin/solidus/promotions", params: {id: [managed_promotion.id, other_promotion.id]}
      }.not_to change(SolidusPromotions::Promotion, :count)

      expect(response).to have_http_status(:forbidden)
    end
  end

  context "when solidus_admin provides a paginate helper" do
    let(:admin_user) { create(:admin_user) }
    let!(:promotion) { create(:solidus_promotion, name: "Paginated Promotion") }
    let(:paginated_records) { [] }

    around do |example|
      records = -> { paginated_records }
      SolidusPromotions::PromotionsController.class_eval do
        # Records calls to SolidusAdmin::ControllerHelpers::Pagination#paginate (solidus_admin >= 0.5),
        # standing in for it with a geared page when the bundled solidus_admin doesn't provide it.
        define_method(:paginate) do |scope, **options|
          records.call << scope
          next super(scope, **options) if defined?(super)

          set_page_and_extract_portion_from(scope)
          @page
        end
        private :paginate
      end
      example.run
    ensure
      SolidusPromotions::PromotionsController.send(:remove_method, :paginate)
    end

    before do
      allow_any_instance_of(SolidusAdmin::BaseController).to receive(:spree_current_user).and_return(admin_user)
    end

    it "paginates the promotions with paginate" do
      get "/admin/solidus/promotions", params: {q: {scope: "all"}}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Paginated Promotion")
      expect(paginated_records.size).to eq(1)
      expect(paginated_records.first).to include(promotion)
    end
  end
end
