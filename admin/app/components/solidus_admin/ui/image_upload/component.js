import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["fileInput", "loading", "uploadContent"]

  highlight() {
    this.element.classList.add("border-solidus-blue", "bg-sky")
  }

  unhighlight() {
    this.element.classList.remove("border-solidus-blue", "bg-sky")
  }

  onDrop(event) {
    this.unhighlight()

    const files = event.dataTransfer.files
    if (files.length > 0) {
      this.fileInputTarget.files = files
      this.submitForm()
    }
  }

  openFileInput() {
    this.fileInputTarget.click()
  }

  submitForm() {
    const fileCount = this.fileInputTarget.files.length
    if (fileCount === 0) return

    this.loadingTarget.classList.remove("hidden")
    this.uploadContentTarget.classList.add("hidden")

    const form = this.fileInputTarget.closest("form")
    if (form) {
      form.requestSubmit()
    }
  }
}
