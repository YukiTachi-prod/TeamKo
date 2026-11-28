pub fn validate_project_name(name: &str) -> Result<(), &'static str> {
    let normalized = name.trim();
    if normalized.is_empty() {
        return Err("A project name cannot be empty.");
    }
    if normalized.chars().count() > 120 {
        return Err("A project name cannot exceed 120 characters.");
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validates_project_name_bounds() {
        assert!(validate_project_name("").is_err());
        assert!(validate_project_name("   ").is_err());
        assert!(validate_project_name(&"p".repeat(121)).is_err());
        assert!(validate_project_name("Thesis Prototype").is_ok());
    }
}
