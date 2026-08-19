# frozen_string_literal: true

# A service layer that handles generating Carton objects when inventory units
# are actually shipped.  It also takes care of things like updating order and
# shipment states and delivering shipment emails as needed.
class Spree::OrderShipping
  def initialize(order)
    @order = order
  end

  # A method that destroys the current shipments on an order, creates new
  # shipments for the line items, and assigns them to the order.
  #
  # @return [Array<Spree::Shipment>] The created shipments
  # @raise [Spree::Order::CannotRebuildShipments] raised if order is completed
  #   or there are any non-pending shipments.
  def create_proposed_shipments
    if @order.completed?
      raise Spree::Order::CannotRebuildShipments.new(I18n.t("spree.cannot_rebuild_shipments_order_completed"))
    elsif @order.shipments.any? { |shipment| !shipment.pending? }
      raise Spree::Order::CannotRebuildShipments.new(I18n.t("spree.cannot_rebuild_shipments_shipments_not_pending"))
    else
      @order.shipments.destroy_all
      @order.shipments.push(*build_coordinator.shipments)
    end
  end

  # A shortcut method that ships *all* shippable inventory units in a shipment in a single
  # carton.  See also {#ship}.
  #
  # @param shipment The shipment to create a carton from.
  # @param external_number An optional external number. e.g. from a shipping company or 3PL.
  # @param tracking_number An optional tracking number.
  # @return The carton created.
  def ship_shipment(shipment, external_number: nil, tracking_number: nil, suppress_mailer: false)
    ship(
      inventory_units: shipment.inventory_units.shippable,
      stock_location: shipment.stock_location,
      address: shipment.order.ship_address,
      shipping_method: shipment.shipping_method,
      shipped_at: Time.current,
      external_number:,
      # TODO: Remove the `|| shipment.tracking` once Shipment#ship! is called by
      # OrderShipping#ship rather than vice versa
      tracking_number: tracking_number || shipment.tracking,
      suppress_mailer:
    )
  end

  # Generate a carton from the supplied inventory units and marks those units
  # as shipped.  Also sends shipment emails if appropriate and updates
  # shipment_states for associated orders.
  #
  # @param inventory_units The units to put in a carton together.
  # @param stock_location The location the carton shipped from.
  # @param address The address the carton was shipped to.
  # @param shipping_method Shipping method used for the carton.
  # @param shipped_at The time at which the shipment was shipped.
  # @param external_number An optional external number. e.g. from a shipping company or 3PL.
  # @param tracking_number An optional tracking number.
  # @return The carton created.
  def ship(inventory_units:, stock_location:, address:, shipping_method:,
    shipped_at: Time.current, external_number: nil, tracking_number: nil, suppress_mailer: false)
    carton = nil

    Spree::InventoryUnit.transaction do
      inventory_units.each(&:ship!)

      carton = Spree::Carton.create!(
        stock_location:,
        address:,
        shipping_method:,
        inventory_units:,
        shipped_at:,
        external_number:,
        suppress_email: suppress_mailer,
        tracking: tracking_number
      )
    end

    inventory_units.map(&:shipment).uniq.each do |shipment|
      if shipment.inventory_units.reload.all? { |iu| iu.shipped? || iu.canceled? }
        shipment.update!(state: "shipped", shipped_at: Time.current, tracking: tracking_number)
      else
        shipment.update!(tracking: tracking_number)
      end
    end

    @order.shipments.reload
    @order.recalculate

    Spree::Bus.publish(:carton_shipped, carton:)
    carton
  end

  private

  # The stock locations a coordinator is allowed to allocate inventory from
  # for the order, in the order it should prefer them.
  #
  # @return [Enumerable<Spree::StockLocation>]
  def stock_locations
    filtered_stock_locations = Spree::Config.stock.location_filter_class.new(
      Spree::StockLocation.active, @order
    ).filter

    Spree::Config.stock.location_sorter_class.new(filtered_stock_locations).sort
  end

  def build_coordinator
    coordinator_class = Spree::Config.stock.coordinator_class

    if accepts_stock_locations?(coordinator_class)
      coordinator_class.new(@order, stock_locations: stock_locations)
    else
      Spree.deprecator.warn(
        "#{coordinator_class} should accept a `stock_locations:` keyword " \
        "argument in its initializer. Solidus will always pass it in a " \
        "future version."
      )

      coordinator_class.new(@order)
    end
  end

  def accepts_stock_locations?(klass)
    klass.instance_method(:initialize).parameters.any? do |type, name|
      type == :keyrest || (type == :key && name == :stock_locations)
    end
  end
end
