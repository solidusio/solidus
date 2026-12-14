# frozen_string_literal: true

# @component "ui/resource_table"
class SolidusAdmin::UI::ResourceTable::ComponentPreview < ViewComponent::Preview
  include SolidusAdmin::Preview

  def overview
    component_subclass = Class.new(component("ui/resource_table")) do
      def self.name
        "SolidusAdmin::MyResourceTable::Component"
      end

      def model_class
        Spree::Order
      end

      def search_key
        :number_cont
      end

      def search_url
        "/admin/orders"
      end

      def columns
        [:number]
      end

      def batch_actions
        [{
          label: "Print",
          action: "print"
        }]
      end
    end

    render component_subclass.new(page: Spree::Order.all.page(1))
  end

  def embedded
    component_subclass = Class.new(component("ui/resource_table")) do
      def self.name
        "SolidusAdmin::MyEmbeddedResourceTable::Component"
      end

      def model_class
        Spree::Order
      end

      def embedded? = true

      def columns
        [:number]
      end
    end

    render component_subclass.new(Spree::Order.all)
  end
end
