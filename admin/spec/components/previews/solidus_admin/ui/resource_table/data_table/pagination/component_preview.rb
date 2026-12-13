# frozen_string_literal: true

# @component "ui/resource_table/data_table/pagination"
class SolidusAdmin::UI::ResourceTable::DataTable::Pagination::ComponentPreview < ViewComponent::Preview
  include SolidusAdmin::Preview

  def overview
    render_with_template
  end

  # @param prev_link
  # @param next_link
  def playground(prev_link: "#1", next_link: "#2")
    render current_component.new(
      prev_link: prev_link.presence,
      next_link: next_link.presence
    )
  end
end
