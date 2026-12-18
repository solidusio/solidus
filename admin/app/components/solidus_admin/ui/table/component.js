import { Controller } from "@hotwired/stimulus"
import { debounce } from "solidus_admin/utils"


export default class extends Controller {
  static targets = [
    "checkbox",
    "headerCheckbox",
    "batchToolbar",
    "scopesToolbar",
    "searchToolbar",
    "searchField",
    "filterToolbar",
    "defaultHeader",
    "batchHeader",
    "tableBody",
    "selectedRowsCount",
    "batchActionButton",
  ]

  static classes = ["selectedRow"]
  static values = {
    mode: { type: String, default: "scopes" },
    sortable: { type: Boolean, default: false },
    batchActionsFormId: String,
    batchActionsFormToken: String,
    searchFormId: String,
    searchFormUrl: String,
    searchFormTurboFrame: String,
  }

  connect() {
    this.ensureExternalForm(this.batchActionsFormIdValue, { method: "post" })
    this.ensureExternalForm(this.searchFormIdValue, {
      method: "get",
      action: this.searchFormUrlValue,
      "data-turbo-action": "replace",
      "data-turbo-frame": this.searchFormTurboFrameValue,
    })
  }

  initialize() {
    // Debounced search function.
    // This method submits the search form after a delay of 200ms.
    // If the function is called again within this delay, the previous call is cleared,
    // effectively ensuring the form is only submitted 200ms after the last call (e.g., user stops typing).
    this.search = debounce(this.search.bind(this), 200)
  }

  // Determine if sortable should be enabled
  modeValueChanged(_current, previous) {
    this.previousMode = previous;

    const shouldSetSortable = this.sortableValue && this.modeValue !== "batch" && this.modeValue !== "search"

    if (shouldSetSortable) {
      this.tableBodyTarget.setAttribute("data-controller", "sortable")
    } else {
      this.tableBodyTarget.removeAttribute("data-controller")
    }
  }

  showSearch({ detail: { avoidFocus } }) {
    this.modeValue = "search"
    this.render()

    if (!avoidFocus) this.searchFieldTarget.focus()
  }

  search() {
    document.getElementById(this.searchFormIdValue).requestSubmit()
  }

  clearSearch() {
    this.searchFieldTarget.value = ""
    this.search()
  }

  resetSearchAndFilters() {
    if (this.hasFilterToolbarTarget) {
      this.filterToolbarTarget.querySelectorAll("fieldset").forEach((fieldset) => (fieldset.disabled = true))
    }

    this.searchFieldTarget.disabled = true
    document.getElementById(this.searchFormIdValue).submit()
  }

  selectRow(event) {
    if (this.checkboxTargets.some((checkbox) => checkbox.checked)) {
      this.modeValue = "batch";
    } else {
      this.modeValue = this.previousMode;
    }

    this.render()
  }

  selectAllRows(event) {
    if (event.target.checked) {
      this.modeValue = "batch";
    } else {
      this.modeValue = this.previousMode;
    }

    this.checkboxTargets.forEach((checkbox) => (checkbox.checked = event.target.checked))

    this.render()
  }

  rowClicked(event) {
    // If the user clicked on a link, button, input or summary, skip the row url visit
    if (event.target.closest("td").contains(event.target.closest("a,select,textarea,button,input,summary"))) return

    if (this.modeValue === "batch") {
      this.toggleCheckbox(event.currentTarget)
    } else if (event.params.url) {
      const url = new URL(event.params.url, "http://dummy.com")
      const params = new URLSearchParams(url.search)
      const frameId = params.get("_turbo_frame")
      const frame = frameId ? { frame: frameId } : {}
      // remove the custom _turbo_frame param from url search:
      params.delete("_turbo_frame")
      url.search = params.toString()

      window.Turbo.visit(url.pathname + url.search, frame)
    }
  }

  toggleCheckbox(row) {
    const checkbox = this.checkboxTargets.find((selection) => row.contains(selection))

    if (checkbox) {
      checkbox.checked = !checkbox.checked
      this.selectRow()
    }
  }

  selectedRows() {
    return this.checkboxTargets.filter((checkbox) => checkbox.checked)
  }

  render() {
    const selectedRows = this.selectedRows()

    if (this.hasSearchFieldTarget) {
      this.searchToolbarTarget.toggleAttribute("hidden", this.modeValue !== "search")
    }

    if (this.hasFilterToolbarTarget) {
      this.filterToolbarTarget.toggleAttribute("hidden", this.modeValue !== "search")
    }

    this.batchToolbarTarget.toggleAttribute("hidden", this.modeValue !== "batch")
    this.batchHeaderTarget.toggleAttribute("hidden", this.modeValue !== "batch")
    this.defaultHeaderTarget.toggleAttribute("hidden", this.modeValue === "batch")

    if (this.hasScopesToolbarTarget) {
      this.scopesToolbarTarget.toggleAttribute("hidden", this.modeValue !== "scopes")
    }

    // Update the rows background color
    this.checkboxTargets.filter((checkbox) =>
      checkbox.closest("tr").classList.toggle(this.selectedRowClass, checkbox.checked)
    )

    // Update the selected rows count
    this.selectedRowsCountTarget.textContent = `${selectedRows.length}`

    // Update the header checkboxes
    this.headerCheckboxTargets.forEach((checkbox) => {
      checkbox.indeterminate = false
      checkbox.checked = false

      if (this.checkboxTargets.length > 0 && selectedRows.length === this.checkboxTargets.length)
        checkbox.checked = true
      else if (selectedRows.length > 0) checkbox.indeterminate = true
    })

    // Update confirmation text
    this.batchActionButtonTargets.forEach((button) => {
      button.dataset.confirmDetails = button.dataset.confirmationTemplate
        .replace("${count}", selectedRows.length)
        .replace(
          "${resource}",
          this.selectedRows().length > 1 ? button.dataset.resourcePlural : button.dataset.resourceSingular,
        );
    });
  }

  /**
   * Creates a hidden, external `<form>` appended to `document.body`, unless
   * a form with the given `id` already exists.
   *
   * Tables may be rendered inside another form (e.g. the product form). HTML
   * does not allow nested forms, so the table's inputs and buttons reference
   * this external form through their `form="<id>"` attribute instead of being
   * wrapped by it.
   *
   * The form is marked `data-turbo-temporary` so a stale copy is never cached
   * with the document. (For example, if the user visits a page by clicking
   * their browser's "back" button, they won't submit a stale form.)
   *
   * @param {string} id - The form id referenced by the table's inputs. When
   *   blank, no form is created.
   * @param {Object<string, string>} attributes - Attributes to set on the
   *   form (e.g. `method`, `action`, `data-turbo-frame`). Blank values are
   *   skipped.
   */
  ensureExternalForm(id, attributes) {
    if (!id || document.getElementById(id)) return

    const form = document.createElement("form")
    form.id = id
    form.hidden = true
    form.setAttribute("data-turbo-temporary", "")
    Object.entries(attributes).forEach(([name, value]) => {
      if (value) form.setAttribute(name, value)
    })
    document.body.appendChild(form)
  }
}
