# frozen_string_literal: true

module Spree
  module Core
    class StockConfiguration < Spree::Preferences::Configuration
      class_name_attribute :coordinator_class, default: "::Spree::Stock::SimpleCoordinator"
      class_name_attribute :estimator_class, default: "::Spree::Stock::Estimator"
      class_name_attribute :location_filter_class, default: "::Spree::Stock::LocationFilter::Active"
      class_name_attribute :location_sorter_class, default: "::Spree::Stock::LocationSorter::Unsorted"
      class_name_attribute :allocator_class, default: "::Spree::Stock::Allocator::OnHandFirst"
      class_name_attribute :inventory_unit_builder_class, default: "::Spree::Stock::InventoryUnitBuilder"
      class_name_attribute :availability_validator_class, default: "::Spree::Stock::AvailabilityValidator"
      class_name_attribute :inventory_validator_class, default: "::Spree::Stock::InventoryValidator"
      class_name_attribute :quantifier_class, default: "::Spree::Stock::Quantifier"
      class_name_attribute :package_builder_class, default: "::Spree::Stock::PackageBuilder"
      class_name_attribute :shipment_builder_class, default: "::Spree::Stock::ShipmentBuilder"

      # The stock locations a coordinator is allowed to allocate inventory
      # from for the given order, in the order it should prefer them.
      #
      # @api private
      # @param order [Spree::Order]
      # @return [Enumerable<Spree::StockLocation>]
      def stock_locations_for(order)
        filtered_stock_locations = location_filter_class.new(
          Spree::StockLocation.active, order
        ).filter

        location_sorter_class.new(filtered_stock_locations).sort
      end
    end
  end
end
