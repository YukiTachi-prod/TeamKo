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
