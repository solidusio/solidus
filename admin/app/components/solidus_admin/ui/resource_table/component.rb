# frozen_string_literal: true

# This component uses the "ui/resource_table/data_table" component to build
# rich tables that act as indexes for Active Record models. Use this as a base
# component. Subclass it and redefine its methods to configure an index
# table panel.
#
# @example
#   class MyRecords < SolidusAdmin::UI::ResourceTable::Component
#     def model_class = MyApplication::MyModel
#
#     def embedded? = true
#
#     def sortable_options
#       {url: ->(record) { solidus_admin.move_my_model_path(record) }}
#     end
#   end
class SolidusAdmin::UI::ResourceTable::Component < SolidusAdmin::BaseComponent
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

  def initialize(resources = nil, page: nil)
    @resources = resources
    @page = page
  end

  def call = render_table

  # Sets the table layout style in the data table component CSS. See
  # +SolidusAdmin::UI::ResourceTable::DataTable::LAYOUTS+ for available layouts.
  #
  # @see +SolidusAdmin::UI::ResourceTable::DataTable::LAYOUTS+
  # @return [Symbol] an available data table layout.
  def layout = :auto

  # Renders the configured data table using the "ui/resource_table/data_table"
  # component and its interface.
  #
  # @return [ActiveSupport::SafeBuffer] the rendered table
  def render_table
    render component("ui/resource_table/data_table").new(
      id: stimulus_id,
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
      embedded: embedded?,
      layout:,
      search: search_options,
      sortable: render_sortable(sortable_options)
    )
  end

  # The Active Record class used for query building, form building, and
  # translation building methods when rendering this component.
  #
  # @return [Class<ActiveRecord::Base>] a model class
  def model_class
  end

  # Sets the (Ransack) method name for search queries (i.e. +:name_cont+).
  #
  # @return [Symbol] a method name
  def search_key
  end

  # Set the URL used to submit a search request when using the data
  # table's search filter (i.e. +solidus_admin.my_model_search_path+). The
  # search bar, scopes, and filters are only rendered when this is present.
  #
  # @return [String, nil] a path or URL
  def search_url
  end

  # When truthy, makes the table rows sortable. The only required field is
  # +:url+, but see +DEFAULT_SORTABLE_OPTIONS+ for a list of overridable fields.
  #
  # @example Sort rows by dragging a handle
  #   def sortable_options
  #     {url: ->(record) { solidus_admin.move_my_model_path(record) }}
  #   end
  # @example Sort rows with custom configuration options
  #   def sortable_options
  #     {
  #       param: :my_custom_param,
  #       handle: {class: "my-handle-class", position: :before},
  #       url: ->(record) { solidus_admin.move_my_model_path(record) }
  #     }
  #   end
  #
  # @return [Hash, nil] a sortable options hash (refer to the example) or +nil+
  #   if the data is not sortable
  def sortable_options
  end

  # The URL visited when a row is clicked.
  #
  # Note that you can add a +_turbo_frame+ query parameter to the URL to
  # load it into a Turbo Frame instead of the whole page.
  #
  # @param _record [ActiveRecord::Base] the record displayed in the row
  # @return [String, nil] a path or URL, or +nil+ to make the row unclickable
  def row_url(_record)
  end

  # Actions that can be performed on selected rows. When truthy, each row
  # presents a checkbox so it can be selected as part of a batch.
  #
  # @example
  #   def batch_actions
  #     [{
  #       label: t(".batch_actions.delete"),
  #       action: solidus_admin.my_models_path,
  #       method: :delete,
  #       icon: "delete-bin-7-line",
  #       require_confirmation: true
  #     }]
  #   end
  #
  # @return [Array<Hash>] an array of action hashes (refer to the example)
  def batch_actions = []

  # Renders tabs above the table for switching between predefined filter
  # views.
  #
  # Scopes depend on a defined +search_url+.
  #
  # @example
  #   def scopes
  #     [
  #       {name: :all, label: t(".scopes.all"), default: true},
  #       {name: :deleted, label: t(".scopes.deleted")}
  #     ]
  #   end
  #
  # @return [Array<Hash>] an array of scope hashes (refer to the example)
  def scopes = []

  # Renders dropdowns next to the search bar for narrowing row results with
  # Ransack predicates. Requires +search_url+.
  #
  # Filters depend on a defined +search_url+.
  #
  # @example
  #   def filters
  #     [{
  #       label: t(".filters.status"),
  #       combinator: "or",
  #       attribute: "state",
  #       predicate: "eq",
  #       options: [["Complete", "complete"], ["Canceled", "canceled"]]
  #     }]
  #   end
  #
  # @return [Array<Hash>] an array of filter hashes (refer to the example)
  def filters = []

  # The columns of the table. A column can be a symbol naming both the model
  # attribute used as the header and the record method used for each cell,
  # or a hash.
  #
  # Hashes take:
  #
  # - +:header+ (a symbol naming a model attribute, a string, a component, or a
  #   lambda)
  # - +:data+ (a symbol naming a record method, a string, a component, or a lambda
  #   receiving the record)
  # - +:col+ (optional attributes to pass to the column's +<col>+ HTML element)
  # - +:wrap+ (an optional flag that lays out the cell contents in a row)
  #
  # @example
  #   def columns
  #     [
  #       :name,
  #       {
  #         header: :price,
  #         data: ->(record) { record.display_price.to_s },
  #         col: {class: "w-24"}
  #       }
  #     ]
  #   end
  #
  # @return [Array<Symbol, Hash>] columns data.
  def columns = []

  # Whether a row is displayed faded, for de-emphasizing records that need
  # no attention.
  #
  # @param _record [ActiveRecord::Base] the record displayed in the row
  # @return [Boolean]
  def row_fade(_record) = false

  # The name of the request parameter holding search, scope, and filter
  # values.
  #
  # @return [Symbol]
  def search_name = :q

  # The current search, scope, and filter values, read from the request
  # parameters named by +search_name+.
  #
  # @return [ActionController::Parameters, nil]
  def search_params = params[search_name]

  # The records displayed in the table. Defaults to the records of the
  # paginated collection in +@page+, or the given +@resources+ when the
  # records are not paginated.
  #
  # @return [Enumerable<ActiveRecord::Base>]
  def rows = @page ? @page.records : @resources

  # The URL of the previous page of records, or +nil+ on the first page or
  # when the records are not paginated.
  #
  # @return [String, nil]
  def prev_page_path
    return unless @page && !@page.first_page?

    page_path(@page.current_page - 1)
  end

  # The URL of the next page of records, or +nil+ on the last page or when
  # the records are not paginated.
  #
  # @return [String, nil]
  def next_page_path
    return unless @page&.next_page

    page_path(@page.next_page)
  end

  # The current URL with its +page+ query parameter set to the given page.
  #
  # @param page [Integer] a page number
  # @return [String]
  def page_path(page)
    "#{request.path}?#{request.query_parameters.merge("page" => page).to_query}"
  end

  # The search configuration passed to the table.
  #
  # Depends on the implementations of +#search_name+, +#search_params+,
  # +#search_url+, +#search_key+, +#filters+, # and +#scopes+.
  #
  # @return [Hash, nil] search options, or +nil+ when there is no +search_url+
  def search_options
    return unless search_url

    {
      name: search_name,
      value: search_params,
      url: search_url,
      searchbar_key: search_key,
      filters:,
      scopes:
    }
  end

  # Whether the table should be presented as embedded in a panel (+true+)
  # or the main component on a page (+false+).
  #
  # @return [true, false] whether the table is an embedded panel
  def embedded? = false

  # Helper utility to provide the structure for a standard, draggable handle.
  #
  # @see +#columns+
  # @return [Hash] a column data hash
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
