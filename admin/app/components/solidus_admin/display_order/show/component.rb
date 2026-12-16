# frozen_string_literal: true

class SolidusAdmin::DisplayOrder::Show::Component < SolidusAdmin::BaseComponent
  include SolidusAdmin::Layout::PageHelpers

  def initialize(taxon: nil)
    @taxon = taxon
  end

  def selected_taxon_options
    @taxon ? [[@taxon.pretty_name, @taxon.id]] : []
  end

  def classifications
    @taxon.classifications.includes(product: :variant_images)
  end
end
