# frozen_string_literal: true

class SolidusAdmin::UI::Pages::Index::Component < SolidusAdmin::BaseComponent
  include SolidusAdmin::Layout::PageHelpers

  # Defines the default sortable options that are rendered to index tables.
  #
  # - +:animation+ defines the animation time in milliseconds for reordering
  #   table rows.
  # - +:param+ is the record attribute to use for updating sort orders.
  # - +:handle+ defines handle settings. Use a false value to disable the
  #   handle column entirely while keeping the table rows sortable. The handle
  #   +:position+ can be either +:before+ or +:after+ and +:class+ defines
  #   the CSS class used in the data attribute that initialize handle
  #   functionality in JavaScript.
  DEFAULT_SORTABLE_OPTIONS = {
    animation: 150,
    param: :position,
    handle: {class: "handle", position: :after}
  }

  Tab = Struct.new(:text, :href, :current, keyword_init: true)

  # Template methods
  def tabs
  end

  def model_class
  end

  def back_url
  end

  def search_key
  end

  def search_url
  end

  def page_actions
  end

  def sidebar
  end

  def sortable_options
  end

  def row_url(_record)
  end

  def batch_actions
    []
  end

  def scopes
    []
  end

  def filters
    []
  end

  def embedded? = false

  def table_summary
  end

  def columns
    []
  end

  def initialize(page:)
    @page = page
  end

  def row_fade(_record)
    false
  end

  def renderable_tabs
    return unless tabs

    tabs.map { |tab| Tab.new(**tab) }
  end

  def title
    model_class.model_name.human(count: 2)
  end

  def search_params
    params[:q]
  end

  def search_name
    :q
  end

  def rows
    @page.records
  end

  def prev_page_path
    page_path(@page.current_page - 1) if @page && !@page.first_page?
  end

  def next_page_path
    page_path(@page.next_page) if @page&.next_page
  end

  def page_path(page)
    "#{request.path}?#{request.query_parameters.merge("page" => page).to_query}"
  end

  def search_options
    return unless search_url

    {
      name: search_name,
      value: search_params,
      url: search_url,
      searchbar_key: search_key,
      filters:,
      scopes:,
      turbo_frame: search_turbo_frame,
      placeholder: search_placeholder
    }
  end

  def search_turbo_frame
  end

  def search_placeholder
  end

  def render_title
    back_url = self.back_url

    safe_join [
      (page_header_back back_url if back_url),
      page_header_title(title)
    ]
  end

  def render_table
    render component("ui/table").new(
      id: stimulus_id,
      embedded: embedded?,
      data: {
        class: model_class,
        rows:,
        fade: -> { row_fade(_1) },
        prev: prev_page_path,
        next: next_page_path,
        columns: render_columns(columns),
        batch_actions:,
        url: -> { row_url(_1) },
        page: @page&.current_page,
        per_page: @page&.limit_value
      },
      search: search_options,
      sortable: render_sortable(sortable_options),
      summary: table_summary
    )
  end

  def render_sidebar
    sidebar = self.sidebar

    page_with_sidebar_aside { sidebar } if sidebar
  end

  # Helper utility to provide the structure for a standard, draggable handle.
  #
  # @see +SolidusAdmin::UI::Table::Component+
  # @return [Hash] a hash that conforms to the shape of a "ui/table"
  #   component table column
  def sortable_handle_column
    {
      header: -> { tag.span(t(".sortable_handle"), class: "sr-only") },
      data: ->(_) {
        handle_class = render_sortable(sortable_options).dig(:handle, :class)

        render component("ui/icon").new(
          name: "draggable",
          class: "w-6 h-6 ml-0.5 cursor-grab #{handle_class} fill-gray-500"
        )
      },
      col: {class: "w-12"}
    }
  end

  def turbo_frames
    []
  end

  private

  def render_columns(cols)
    return cols unless (sortable = render_sortable(sortable_options))
    return cols unless (handle_settings = sortable.dig(:handle))

    case handle_settings.dig(:position)
    when :before then cols.prepend(sortable_handle_column)
    when :after then cols.append(sortable_handle_column)
    else cols
    end
  end

  def render_sortable(options)
    return false if options.blank?

    DEFAULT_SORTABLE_OPTIONS.deep_merge(options)
  end
end
