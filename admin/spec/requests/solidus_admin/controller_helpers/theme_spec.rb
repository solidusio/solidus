# frozen_string_literal: true

require "spec_helper"

RSpec.describe "SolidusAdmin::ControllerHelpers::Theme", type: :request do
  let(:admin_user) { create(:admin_user) }

  before do
    allow_any_instance_of(SolidusAdmin::BaseController).to receive(:spree_current_user).and_return(admin_user)
  end

  it "redirects back to the current page, keeping the other query parameters" do
    get solidus_admin.orders_path, params: {switch_to_theme: "solidus_dark", system_theme: "dark", q: {number_cont: "R1"}}

    expect(response).to redirect_to(solidus_admin.orders_path(q: {number_cont: "R1"}, account_menu_open: true))
    expect(session[:admin_dark_theme]).to eq("solidus_dark")
  end

  it "does not let request parameters change the redirect host or path" do
    get solidus_admin.orders_path, params: {
      switch_to_theme: "solidus_dark",
      host: "evil.example",
      protocol: "https",
      port: "8080",
      script_name: "//evil.example",
      only_path: "true"
    }

    expect(response).to have_http_status(:found)
    location = URI.parse(response.location)
    expect(location.host).to eq("www.example.com")
    expect(location.path).to eq(solidus_admin.orders_path)
  end
end
