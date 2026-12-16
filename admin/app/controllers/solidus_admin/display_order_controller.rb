# frozen_string_literal: true

module SolidusAdmin
  class DisplayOrderController < SolidusAdmin::BaseController
    def show
      taxon_id = params.dig(:classification, :taxon_id).presence
      taxon = Spree::Taxon.find(taxon_id) if taxon_id

      render component("display_order/show").new(taxon:)
    end

    private

    def authorization_subject = Spree::Classification
  end
end
