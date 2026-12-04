# frozen_string_literal: true

class SolidusAdmin::UI::Pages::Index::Component < SolidusAdmin::BaseComponent
  include SolidusAdmin::Layout::PageHelpers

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

  def render_table(**options)
    render component("ui/table").new(
      id: stimulus_id,
      embedded: embedded?,
      data: {
        class: model_class,
        rows:,
        fade: -> { row_fade(_1) },
        prev: prev_page_path,
        next: next_page_path,
        columns:,
        batch_actions:,
        url: -> { row_url(_1) },
        page: @page&.current_page,
        per_page: @page&.limit_value
      },
      search: search_options,
      sortable: sortable_options,
      summary: table_summary
    )
  end

  def render_sidebar
    sidebar = self.sidebar

    page_with_sidebar_aside { sidebar } if sidebar
  end

  def turbo_frames
    []
  end
end
