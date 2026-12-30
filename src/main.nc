mod tasks_api

pub type TaskId = i64 where self > 0
pub type Priority = i64 where self >= 1 && self <= 5
pub type Port = u32 where self >= 1 && self <= 65535

#[derive(Json, OpenApi)]
pub struct Todo {
    id: i64,
    title: str,
    priority: i64,
    done: bool,
}

#[derive(Json, OpenApi)]
pub struct CreateTodoInput {
    title: str,
    priority: i64,
}

#[derive(Json, OpenApi)]
pub struct UpdateTodoInput {
    title: opt[str],
    priority: opt[i64],
    done: opt[bool],
}

#[derive(Json, OpenApi)]
pub struct TodoIdInput {
    id: i64,
}

#[get("/health")]
pub fn health() -> str {
    return "ok"
}

#[get("/tasks")]
pub fn list_tasks() -> vec[Todo] {
    return []
}

#[post("/tasks/get")]
pub fn get_task(input: TodoIdInput) -> Todo {
    return Todo { id: input.id, title: "Sample task", priority: 3, done: false }
}

#[post("/tasks")]
pub fn create_task(input: CreateTodoInput) -> Todo {
    return Todo { id: 1, title: input.title, priority: input.priority, done: false }
}

#[patch("/tasks")]
pub fn update_task(input: UpdateTodoInput) -> Todo {
    return Todo { id: 1, title: "Updated task", priority: 3, done: true }
}

#[post("/tasks/delete")]
pub fn delete_task(input: TodoIdInput) -> str {
    return "deleted"
}

fn main() -> i64 uses [IO] {
    let port = Port(3000)
    print("nc-tasks-app ready")
    if port.raw() > 0 {
        return 0
    }
    return 1
}
