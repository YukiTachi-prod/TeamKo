use crate::TaskStatus;

pub fn can_transition(from: TaskStatus, to: TaskStatus) -> bool {
    from == to || matches!(
        (from, to),
        (TaskStatus::Backlog, TaskStatus::Todo)
            | (TaskStatus::Todo, TaskStatus::Backlog)
            | (TaskStatus::Todo, TaskStatus::InProgress)
            | (TaskStatus::InProgress, TaskStatus::Todo)
            | (TaskStatus::InProgress, TaskStatus::InReview)
            | (TaskStatus::InReview, TaskStatus::InProgress)
            | (TaskStatus::InReview, TaskStatus::Completed)
            | (TaskStatus::Completed, TaskStatus::Todo)
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn allows_expected_workflow_transitions() {
        assert!(can_transition(TaskStatus::Backlog, TaskStatus::Todo));
        assert!(can_transition(TaskStatus::Todo, TaskStatus::InProgress));
        assert!(can_transition(TaskStatus::InProgress, TaskStatus::InReview));
        assert!(can_transition(TaskStatus::InReview, TaskStatus::Completed));
        assert!(can_transition(TaskStatus::Completed, TaskStatus::Todo));
    }

    #[test]
    fn blocks_direct_backlog_to_completed() {
        assert!(!can_transition(TaskStatus::Backlog, TaskStatus::Completed));
    }
}
