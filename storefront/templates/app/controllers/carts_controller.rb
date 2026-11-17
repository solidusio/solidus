# frozen_string_literal: true

class CartsController < StoreController
  helper "spree/products", "orders"

  respond_to :html

  before_action :assign_order, only: :update
  # note: do not lock the #show action because that's where we redirect when we fail to acquire a lock
  around_action :lock_order, only: :update

  # Shows the current incomplete order from the session
  def show
    @order = current_order(build_order_if_necessary: true)
    authorize! :edit, @order, cookies.signed[:guest_token]
    if params[:id] && @order.number != params[:id]
      flash[:error] = t("spree.cannot_edit_orders")
      redirect_to cart_path
    end
  end

  def update
    authorize! :update, @order, cookies.signed[:guest_token]
    if @order.contents.update_cart(order_params)
      @order.next if params.key?(:checkout) && @order.cart?

      respond_to do |format|
        format.html do
          if params.key?(:checkout)
            redirect_to checkout_state_path(@order.checkout_steps.first)
          else
            redirect_to cart_path
          end
        end
      end
    else
      render action: :show
    end
  end

  def empty
    if (@order = current_order)
      authorize! :update, @order, cookies.signed[:guest_token]
      @order.empty!
    end

    redirect_to cart_path
  end

  private

  def accurate_title
    t("spree.shopping_cart")
  end

  def order_params
    if params[:order]
      prevent_line_item_variant_update
      params[:order].permit(*permitted_cart_attributes)
    else
      {}
    end
  end

  def prevent_line_item_variant_update
    line_items_attributes = params[:order][:line_items_attributes]
    return unless line_items_attributes

    line_items_attributes = line_items_attributes.values unless line_items_attributes.is_a?(Array)
    line_items_attributes.each do |line_item_attributes|
      line_item_attributes.delete(:variant_id) if line_item_attributes[:id].present?
    end
  end

  def permitted_cart_attributes
    permitted_attributes.customer_metadata_attributes +
      [
        :email,
        line_items_attributes: permitted_line_item_attributes,
      ]
  end

  def assign_order
    @order = current_order
    unless @order
      flash[:error] = t("spree.order_not_found")
      redirect_to(root_path) && return
    end
  end
end
