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
