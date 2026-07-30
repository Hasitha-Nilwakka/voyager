output "state_bucket" {
  value = google_storage_bucket.terraform_state.name
}

output "projects" {
  value = {
    for key, project in google_project.environment : key => {
      id     = project.project_id
      number = project.number
    }
  }
}
