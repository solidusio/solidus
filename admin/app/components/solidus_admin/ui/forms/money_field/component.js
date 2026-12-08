import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["symbol"]

  updateSymbol(event) {
    this.symbolTarget.textContent = event.target.selectedOptions[0].dataset.symbol
  }
}
