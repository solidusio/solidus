# frozen_string_literal: true

class SolidusAdmin::Products::Form::Media::Table::Component < SolidusAdmin::UI::ResourceTable::Component
  def initialize(product)
    @product = product
  end

  def model_class = Spree::Image

  def embedded? = true

  def rows = @product.images

  def sortable_options
    {
      url: ->(image) { solidus_admin.move_product_image_path(@product, image) },
      turbo_frame: :product_media_frame
    }
  end

  def batch_actions
    [
      {
        label: t(".batch_actions.destroy"),
        action: solidus_admin.product_images_path(@product),
        method: :delete,
        icon: "delete-bin-7-line",
        require_confirmation: true
      }
    ]
  end

  def columns
    [
      {
        header: -> { tag.span(t(".image"), class: "sr-only") },
        data: ->(image) { render component("ui/thumbnail").for(image, size: :l) },
        col: {class: "w-28"}
      },
      {
        header: t(".filename"),
        data: ->(image) {
          render component("products/form/filename_info")
            .new(filename: image.attachment.filename)
        }
      },
      {
        header: -> { tag.span(t(".featured"), class: "sr-only") },
        data: ->(image) {
          return unless image.position == 1
          render component("ui/badge").new(name: t(".featured"), color: :green)
        }
      },
      {
        header: t(".date_added"),
        data: ->(image) { image.created_at.strftime("%b %d, %Y") }
      },
      {
        header: t(".size"),
        data: ->(image) {
          return unless (attachment = image.attachment)&.attached?
          number_to_human_size(attachment.byte_size)
        }
      },
      {
        header: -> { tag.span(t(".edit"), class: "sr-only") },
        data: ->(image) {
          render component("ui/button").new(
            tag: :a,
            href: solidus_admin.edit_product_image_path(@product, image),
            scheme: :ghost,
            icon: "pencil-line",
            "aria-label": t(".edit"),
            data: {turbo_frame: :edit_image_modal}
          )
        },
        col: {class: "w-12"}
      }
    ]
  end
end
