use thiserror::Error;

#[derive(Debug, Error, Eq, PartialEq)]
pub enum ValidationError {
    #[error("A task title cannot be empty.")]
    EmptyTaskTitle,
    #[error("A task title cannot exceed 200 characters.")]
    TaskTitleTooLong,
    #[error("A tag name cannot be empty.")]
    EmptyTagName,
    #[error("A tag name cannot exceed 40 characters.")]
    TagNameTooLong,
    #[error("A comment cannot be empty.")]
    EmptyComment,
    #[error("A comment cannot exceed 2000 characters.")]
    CommentTooLong,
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

pub fn validate_tag_name(name: &str) -> Result<(), ValidationError> {
    let normalized = name.trim();
    if normalized.is_empty() {
        return Err(ValidationError::EmptyTagName);
    }
    if normalized.chars().count() > 40 {
        return Err(ValidationError::TagNameTooLong);
    }
    Ok(())
}

pub fn validate_comment_body(body: &str) -> Result<(), ValidationError> {
    let normalized = body.trim();
    if normalized.is_empty() {
        return Err(ValidationError::EmptyComment);
    }
    if normalized.chars().count() > 2000 {
        return Err(ValidationError::CommentTooLong);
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

    #[test]
    fn validates_tag_names() {
        assert_eq!(validate_tag_name("  "), Err(ValidationError::EmptyTagName));
        assert_eq!(
            validate_tag_name(&"t".repeat(41)),
            Err(ValidationError::TagNameTooLong)
        );
        assert_eq!(validate_tag_name("chapter-1"), Ok(()));
    }

    #[test]
    fn validates_comment_bodies() {
        assert_eq!(validate_comment_body(""), Err(ValidationError::EmptyComment));
        assert_eq!(
            validate_comment_body(&"c".repeat(2001)),
            Err(ValidationError::CommentTooLong)
        );
        assert_eq!(validate_comment_body("Looks ready for review."), Ok(()));
    }
}
