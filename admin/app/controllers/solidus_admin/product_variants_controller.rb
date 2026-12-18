# frozen_string_literal: true

module SolidusAdmin
  class ProductVariantsController < SolidusAdmin::BaseController
    before_action :load_product
    before_action :load_variant, only: [:edit, :update]

    def new
      render form_component(@product.variants.new)
    end

    def create
      save_variant(@product.variants.new(variant_params), t(".success"))
    end

    def edit
      render form_component(
        @variant,
        price: {amount: @variant.price},
        stock_quantities: @variant.stock_items.to_h { [_1.stock_location_id.to_s, _1.count_on_hand] },
        backorderable: @variant.stock_items.any?(&:backorderable)
      )
    end

    def update
      @variant.assign_attributes(variant_params)
      save_variant(@variant, t(".success"))
    end

    def destroy
      variants = @product.variants.where(id: Array.wrap(params[:id]))
      count = variants.size
      variants.destroy_all

      respond_with_variants(t(".success", count:))
    end

    private

    def save_variant(variant, notice)
      apply_price(variant)

      ActiveRecord::Base.transaction do
        variant.save!
        update_stock(variant)
      end

      respond_with_variants(notice)
    rescue ActiveRecord::RecordInvalid
      respond_to do |format|
        format.html { render form_component(variant), status: :unprocessable_entity }
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(:product_variant_form, form_component(variant)),
            status: :unprocessable_entity
        end
      end
    end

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
            turbo_stream.update(:product_variant_form, nil),
            turbo_stream.replace(:flash_toasts, component("layout/flashes").new)
          ]
        end
      end
    end

    def load_product
      @product = Spree::Product.friendly.find(params[:product_id])
    end

    def load_variant
      @variant = @product.variants.find(params[:id])
    end

    def form_component(variant, price: price_params, stock_quantities: params.fetch(:stock_quantities, {}), backorderable: params[:backorderable] == "1")
      component("products/show/variants/form").new(product: @product, variant:, price:, stock_quantities:, backorderable:)
    end

    def apply_price(variant)
      return if price_params[:amount].blank?

      country_iso = price_params[:country_iso].presence
      if country_iso
        price = variant.prices.detect { _1.country_iso == country_iso && _1.currency == Spree::Config.currency }
        price ||= variant.prices.build(country_iso:, currency: Spree::Config.currency)
        price.amount = price_params[:amount]
      else
        variant.price = price_params[:amount]
      end
    end

    def update_stock(variant)
      Spree::StockLocation.active.each do |stock_location|
        quantity = params.dig(:stock_quantities, stock_location.id.to_s).presence
        stock_item = variant.stock_items.find_by(stock_location:)
        next unless quantity || stock_item

        stock_item ||= stock_location.propagate_variant(variant)
        stock_item.update!(backorderable: params[:backorderable] == "1")

        adjustment = quantity.to_i - stock_item.count_on_hand if quantity

        next unless adjustment&.nonzero?

        stock_item.stock_movements.create!(
          quantity: adjustment,
          originator: current_solidus_admin_user
        )
      end
    end

    def variant_params
      params.fetch(:variant, {}).permit(:sku, :track_inventory, option_value_ids: [])
    end

    def price_params
      params.fetch(:price, {}).permit(:amount, :country_iso)
    end

    def authorization_subject = Spree::Variant
  end
end
