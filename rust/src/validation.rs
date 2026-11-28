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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_empty_and_whitespace_titles() {
        assert_eq!(validate_task_title(""), Err(ValidationError::EmptyTaskTitle));
        assert_eq!(
            validate_task_title("   \t\n "),
            Err(ValidationError::EmptyTaskTitle)
        );
    }

    #[test]
    fn rejects_titles_over_200_chars() {
        let too_long = "a".repeat(201);
        assert_eq!(
            validate_task_title(&too_long),
            Err(ValidationError::TaskTitleTooLong)
        );
    }

    #[test]
    fn accepts_valid_title_at_limit() {
        let exact = "a".repeat(200);
        assert_eq!(validate_task_title(&exact), Ok(()));
    }
}
