use crate::{TaskStatus, validation};

/// Checks a task title before it is accepted by the application.
pub fn validate_task_title(title: String) -> Result<(), String> {
    validation::validate_task_title(&title).map_err(|error| error.to_string())
}

/// Checks a tag name before it is saved.
pub fn validate_tag_name(name: String) -> Result<(), String> {
    validation::validate_tag_name(&name).map_err(|error| error.to_string())
}

/// Checks a task comment body before it is posted.
pub fn validate_comment_body(body: String) -> Result<(), String> {
    validation::validate_comment_body(&body).map_err(|error| error.to_string())
}

/// Returns the stable status keys presented by the task manager.
pub fn task_statuses() -> Vec<TaskStatus> {
    TaskStatus::ALL.to_vec()
}
