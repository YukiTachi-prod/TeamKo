use thiserror::Error;

#[derive(Debug, Error, Eq, PartialEq)]
pub enum ValidationError {
    #[error("A task title cannot be empty.")]
    EmptyTaskTitle,
    #[error("A task title cannot exceed 200 characters.")]
    TaskTitleTooLong,
}

pub fn validate_task_title(title: &str) -> Result<(), ValidationError> {
    let normalized = title.trim();
    if normalized.is_empty() {
        return Err(ValidationError::EmptyTaskTitle);
    }
    if normalized.chars().count() > 200 {
        return Err(ValidationError::TaskTitleTooLong);
    }
    Ok(())
}
