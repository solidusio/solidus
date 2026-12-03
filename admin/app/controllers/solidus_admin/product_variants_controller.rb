# frozen_string_literal: true

module SolidusAdmin
  class ProductVariantsController < SolidusAdmin::BaseController
    before_action :load_product

    def new
      render new_component(@product.variants.new)
    end

    def create
      variant = @product.variants.new(variant_params)
      variant.prices.build(amount: price_params[:amount], country_iso: price_params[:country_iso].presence, currency: Spree::Config.currency) if price_params[:amount].present?

      ActiveRecord::Base.transaction do
        variant.save!
        update_stock(variant)
      end

      respond_with_variants(t(".success"))
    rescue ActiveRecord::RecordInvalid
      respond_to do |format|
        format.html { render new_component(variant), status: :unprocessable_entity }
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(:new_product_variant, new_component(variant)),
            status: :unprocessable_entity
        end
      end
    end

    def destroy
      variants = @product.variants.where(id: Array.wrap(params[:id]))
      count = variants.size
      variants.destroy_all

      respond_with_variants(t(".success", count:))
    end

    private

    def respond_with_variants(notice)
      respond_to do |format|
        format.html { redirect_to @product, status: :see_other, notice: }

        format.turbo_stream do
          flash.now[:notice] = notice
          render turbo_stream: [
            turbo_stream.replace(
              helpers.dom_id(@product, :variants),
              component("products/form/variants").new(product: @product)
            ),
            turbo_stream.update(:new_product_variant, nil),
            turbo_stream.replace(:flash_toasts, component("layout/flashes").new)
          ]
        end
      end
    end

    def load_product
      @product = Spree::Product.friendly.find(params[:product_id])
    end

    def new_component(variant)
      component("products/show/variants/new").new(
        product: @product,
        variant:,
        price: price_params,
        stock_quantities: params.fetch(:stock_quantities, {}),
        backorderable: params[:backorderable] == "1"
      )
    end

    def update_stock(variant)
      Spree::StockLocation.active.each do |stock_location|
        quantity = params.dig(:stock_quantities, stock_location.id.to_s).presence
        stock_item = variant.stock_items.find_by(stock_location:)
        next unless quantity || stock_item

        stock_item ||= stock_location.propagate_variant(variant)
        stock_item.update!(backorderable: params[:backorderable] == "1")
        stock_item.set_count_on_hand(quantity.to_i) if quantity
      end
    end

    def variant_params
      params.require(:variant).permit(:sku, :track_inventory, option_value_ids: [])
    end

    def price_params
      params.fetch(:price, {}).permit(:amount, :country_iso)
    end

    def authorization_subject = Spree::Variant
  end
end
