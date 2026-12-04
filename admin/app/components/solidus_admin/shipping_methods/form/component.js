import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["stockLocationCheckbox", "stockLocations"]

  connect() {
    this.toggle()
  }

  toggle() {
    this.stockLocationsTarget.classList.toggle("hidden", this.stockLocationCheckboxTarget.checked)
  }
}
