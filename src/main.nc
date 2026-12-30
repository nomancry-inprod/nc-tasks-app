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

pub struct TaskStore {
    items: vec[Todo],
    next_id: i64,
}

pub struct StoreResult {
    store: TaskStore,
    item: Todo,
}

pub struct DispatchResult {
    store: TaskStore,
    response: str,
}

pub fn store_new() -> TaskStore {
    return TaskStore { items: [], next_id: 1 }
}

pub fn is_valid_priority(p: i64) -> bool {
    return p >= 1 && p <= 5
}

pub fn store_create(store: TaskStore, input: CreateTodoInput) -> res[StoreResult, str] {
    let trimmed = str_trim(input.title)
    if str_len(trimmed) == 0 {
        return Err("title must not be empty")
    }
    if !is_valid_priority(input.priority) {
        return Err("priority must be between 1 and 5")
    }
    let item = Todo {
        id: store.next_id,
        title: trimmed,
        priority: input.priority,
        done: false,
    }
    let mut items = store.items
    items.push(item)
    let next_store = TaskStore { items: items, next_id: store.next_id + 1 }
    return Ok(StoreResult { store: next_store, item: item })
}

pub fn store_get(store: TaskStore, id: i64) -> opt[Todo] {
    let n = store.items.len()
    let mut i: i64 = 0
    while i < n {
        let cur = store.items[i]
        if cur.id == id {
            return Some(cur)
        }
        i = i + 1
    }
    return None
}

pub fn store_update(store: TaskStore, id: i64, input: UpdateTodoInput) -> res[StoreResult, str] {
    match input.priority {
        Some(p) => {
            if !is_valid_priority(p) {
                return Err("priority must be between 1 and 5")
            }
        }
        None => {}
    }
    match input.title {
        Some(t) => {
            if str_len(str_trim(t)) == 0 {
                return Err("title must not be empty")
            }
        }
        None => {}
    }

    let n = store.items.len()
    let mut i: i64 = 0
    let mut found = false
    let mut updated = Todo { id: id, title: "", priority: 3, done: false }
    let mut out: vec[Todo] = []

    while i < n {
        let cur = store.items[i]
        if cur.id == id {
            let mut next_title = cur.title
            match input.title {
                Some(t) => { next_title = str_trim(t) }
                None => {}
            }
            let mut next_priority = cur.priority
            match input.priority {
                Some(p) => { next_priority = p }
                None => {}
            }
            let mut next_done = cur.done
            match input.done {
                Some(d) => { next_done = d }
                None => {}
            }
            updated = Todo {
                id: cur.id,
                title: next_title,
                priority: next_priority,
                done: next_done,
            }
            out.push(updated)
            found = true
        } else {
            out.push(cur)
        }
        i = i + 1
    }

    if !found {
        return Err("task not found")
    }
    let next_store = TaskStore { items: out, next_id: store.next_id }
    return Ok(StoreResult { store: next_store, item: updated })
}

pub fn store_delete(store: TaskStore, id: i64) -> res[TaskStore, str] {
    let n = store.items.len()
    let mut i: i64 = 0
    let mut found = false
    let mut out: vec[Todo] = []

    while i < n {
        let cur = store.items[i]
        if cur.id == id {
            found = true
        } else {
            out.push(cur)
        }
        i = i + 1
    }

    if !found {
        return Err("task not found")
    }
    return Ok(TaskStore { items: out, next_id: store.next_id })
}

pub fn todo_to_json(t: Todo) -> str {
    let p1 = str_format_i64("{\"id\":", t.id, ",\"title\":\"")
    let p2 = str_concat(p1, json_escape(t.title))
    let p3 = str_format_i64("\",\"priority\":", t.priority, ",\"done\":")
    let mut done_s = "false}"
    if t.done {
        done_s = "true}"
    }
    let p4 = str_concat(str_concat(p2, p3), done_s)
    return p4
}

pub fn todos_to_json(items: vec[Todo]) -> str {
    let n = items.len()
    let mut acc = "["
    let mut i: i64 = 0
    while i < n {
        if i > 0 {
            acc = str_concat(acc, ",")
        }
        acc = str_concat(acc, todo_to_json(items[i]))
        i = i + 1
    }
    return str_concat(acc, "]")
}

pub fn json_error(code: i64, reason: str) -> str {
    let s1 = str_format_i64("{\"code\":", code, ",\"error\":\"")
    let s2 = str_concat(s1, json_escape(reason))
    return str_concat(s2, "\"}")
}

pub fn http_json(status: i64, body: str) -> str {
    return http_format_response(status, "application/json; charset=utf-8", body)
}

pub fn http_text(status: i64, body: str) -> str {
    return http_format_response(status, "text/plain; charset=utf-8", body)
}

pub fn extract_body(raw_req: str) -> str {
    let parts = str_split(raw_req, "\r\n\r\n")
    match parts.get(1) {
        Some(body) => return body,
        None => return "",
    }
    return ""
}

pub fn parse_id_field(raw_json: str) -> res[i64, str] {
    match json_get(raw_json, "id") {
        Some(v) => {
            match json_parse_i64(str_trim(v)) {
                Ok(n) => {
                    if n <= 0 {
                        return Err("id must be positive")
                    }
                    return Ok(n)
                }
                Err(_e) => return Err("id must be an integer"),
            }
        }
        None => return Err("missing required field: id"),
    }
}

pub fn dispatch(store: TaskStore, raw_req: str) -> DispatchResult {
    let method = http_parse_method(raw_req)
    let path = http_parse_path(raw_req)
    let body = extract_body(raw_req)

    if str_eq(path, "/health") {
        if str_eq(method, "GET") {
            return DispatchResult { store: store, response: http_text(200, "ok") }
        }
        return DispatchResult { store: store, response: http_json(405, json_error(405, "method not allowed")) }
    }

    if str_eq(path, "/tasks") {
        if str_eq(method, "GET") {
            return DispatchResult { store: store, response: http_json(200, todos_to_json(store.items)) }
        }
        if str_eq(method, "POST") {
            let mut title = ""
            match json_get(body, "title") {
                Some(v) => { title = v }
                None => return DispatchResult { store: store, response: http_json(400, json_error(400, "missing required field: title")) },
            }
            let mut priority: i64 = 3
            match json_get(body, "priority") {
                Some(v) => {
                    match json_parse_i64(str_trim(v)) {
                        Ok(n) => { priority = n }
                        Err(_e) => return DispatchResult { store: store, response: http_json(400, json_error(400, "priority must be an integer")) },
                    }
                }
                None => {}
            }
            let create_in = CreateTodoInput { title: title, priority: priority }
            match store_create(store, create_in) {
                Ok(sr) => return DispatchResult { store: sr.store, response: http_json(201, todo_to_json(sr.item)) },
                Err(e) => return DispatchResult { store: store, response: http_json(400, json_error(400, e)) },
            }
        }
        if str_eq(method, "PATCH") {
            let mut id: i64 = 0
            match parse_id_field(body) {
                Ok(n) => { id = n }
                Err(e) => return DispatchResult { store: store, response: http_json(400, json_error(400, e)) },
            }
            let mut opt_title: opt[str] = None
            match json_get(body, "title") {
                Some(v) => { opt_title = Some(v) }
                None => {}
            }
            let mut opt_priority: opt[i64] = None
            match json_get(body, "priority") {
                Some(v) => {
                    match json_parse_i64(str_trim(v)) {
                        Ok(n) => { opt_priority = Some(n) }
                        Err(_e) => return DispatchResult { store: store, response: http_json(400, json_error(400, "priority must be an integer")) },
                    }
                }
                None => {}
            }
            let mut opt_done: opt[bool] = None
            match json_get(body, "done") {
                Some(v) => {
                    let tv = str_trim(v)
                    if str_eq(tv, "true") {
                        opt_done = Some(true)
                    } else if str_eq(tv, "false") {
                        opt_done = Some(false)
                    } else {
                        return DispatchResult { store: store, response: http_json(400, json_error(400, "done must be a boolean")) }
                    }
                }
                None => {}
            }
            let update_in = UpdateTodoInput { title: opt_title, priority: opt_priority, done: opt_done }
            match store_update(store, id, update_in) {
                Ok(sr) => return DispatchResult { store: sr.store, response: http_json(200, todo_to_json(sr.item)) },
                Err(e) => {
                    let mut code: i64 = 400
                    if str_eq(e, "task not found") {
                        code = 404
                    }
                    return DispatchResult { store: store, response: http_json(code, json_error(code, e)) }
                }
            }
        }
        return DispatchResult { store: store, response: http_json(405, json_error(405, "method not allowed")) }
    }

    if str_eq(path, "/tasks/get") {
        if !str_eq(method, "POST") {
            return DispatchResult { store: store, response: http_json(405, json_error(405, "method not allowed")) }
        }
        match parse_id_field(body) {
            Ok(id) => {
                match store_get(store, id) {
                    Some(t) => return DispatchResult { store: store, response: http_json(200, todo_to_json(t)) },
                    None => return DispatchResult { store: store, response: http_json(404, json_error(404, "task not found")) },
                }
            }
            Err(e) => return DispatchResult { store: store, response: http_json(400, json_error(400, e)) },
        }
    }

    if str_eq(path, "/tasks/delete") {
        if !str_eq(method, "POST") {
            return DispatchResult { store: store, response: http_json(405, json_error(405, "method not allowed")) }
        }
        match parse_id_field(body) {
            Ok(id) => {
                match store_delete(store, id) {
                    Ok(next_store) => return DispatchResult { store: next_store, response: http_text(200, "deleted") },
                    Err(e) => return DispatchResult { store: store, response: http_json(404, json_error(404, e)) },
                }
            }
            Err(e) => return DispatchResult { store: store, response: http_json(400, json_error(400, e)) },
        }
    }

    return DispatchResult { store: store, response: http_json(404, json_error(404, "route not found")) }
}

// Contract signatures preserved for `nc gen client-ts` (matches web/src/api.ts)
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
    return Todo { id: input.id, title: "", priority: 3, done: false }
}

#[post("/tasks")]
pub fn create_task(input: CreateTodoInput) -> Todo {
    return Todo { id: 1, title: input.title, priority: input.priority, done: false }
}

#[patch("/tasks")]
pub fn update_task(input: UpdateTodoInput) -> Todo {
    let mut t = ""
    match input.title {
        Some(v) => { t = v }
        None => {}
    }
    let mut p: i64 = 3
    match input.priority {
        Some(v) => { p = v }
        None => {}
    }
    let mut d = false
    match input.done {
        Some(v) => { d = v }
        None => {}
    }
    return Todo { id: 1, title: t, priority: p, done: d }
}

#[post("/tasks/delete")]
pub fn delete_task(_input: TodoIdInput) -> str {
    return "deleted"
}

fn main() -> i64 uses [IO, Net.Listen] {
    let port = Port(3000)
    let s0 = store_new()

    // End-to-end CRUD self-checks through dispatch()
    let r_health = dispatch(s0, "GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n")
    assert(str_starts_with(r_health.response, "HTTP/1.1 200 OK"))

    let r_empty = dispatch(r_health.store, "GET /tasks HTTP/1.1\r\nHost: localhost\r\n\r\n")
    assert(str_starts_with(r_empty.response, "HTTP/1.1 200 OK"))
    assert(str_contains(r_empty.response, "[]"))

    let r_create = dispatch(r_empty.store, "POST /tasks HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\n\r\n{\"title\":\"Ship v4.4.0\",\"priority\":1}")
    assert(str_starts_with(r_create.response, "HTTP/1.1 201 Created"))
    assert(str_contains(r_create.response, "\"id\":1"))
    assert(str_contains(r_create.response, "\"title\":\"Ship v4.4.0\""))

    let r_bad_p = dispatch(r_create.store, "POST /tasks HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\n\r\n{\"title\":\"Bad\",\"priority\":9}")
    assert(str_starts_with(r_bad_p.response, "HTTP/1.1 400 Bad Request"))

    let r_get = dispatch(r_bad_p.store, "POST /tasks/get HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\n\r\n{\"id\":1}")
    assert(str_starts_with(r_get.response, "HTTP/1.1 200 OK"))
    assert(str_contains(r_get.response, "\"done\":false"))

    let r_patch = dispatch(r_get.store, "PATCH /tasks HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\n\r\n{\"id\":1,\"done\":true,\"priority\":2}")
    assert(str_starts_with(r_patch.response, "HTTP/1.1 200 OK"))
    assert(str_contains(r_patch.response, "\"done\":true"))
    assert(str_contains(r_patch.response, "\"priority\":2"))

    let r_del = dispatch(r_patch.store, "POST /tasks/delete HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\n\r\n{\"id\":1}")
    assert(str_starts_with(r_del.response, "HTTP/1.1 200 OK"))

    let r_miss = dispatch(r_del.store, "POST /tasks/get HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\n\r\n{\"id\":1}")
    assert(str_starts_with(r_miss.response, "HTTP/1.1 404 Not Found"))

    let r_405 = dispatch(r_miss.store, "DELETE /health HTTP/1.1\r\nHost: localhost\r\n\r\n")
    assert(str_starts_with(r_405.response, "HTTP/1.1 405 Method Not Allowed"))

    let r_404 = dispatch(r_405.store, "GET /nope HTTP/1.1\r\nHost: localhost\r\n\r\n")
    assert(str_starts_with(r_404.response, "HTTP/1.1 404 Not Found"))

    let fd = tcp_listen_addr("127.0.0.1", 0)
    if fd >= 0 {
        let bound_port = tcp_listen_port(fd)
        tcp_close(fd)
        print(str_format_i64("nc-tasks-app: loopback bind ok on ephemeral port ", bound_port, ""))
    }
    print(str_format_i64("nc-tasks-app: CRUD self-checks passed (default port ", port.raw() as i64, ")"))
    return 0
}
