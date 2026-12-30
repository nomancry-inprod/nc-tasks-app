mod validators

pub type Priority = i64 where self >= 1 && self <= 5
pub type Port = u32 where self >= 1 && self <= 65535

pub fn is_valid_priority(value: i64) -> bool {
    return value >= 1 && value <= 5
}

pub fn clamp_priority(value: i64) -> i64 {
    if value < 1 {
        return 1
    }
    if value > 5 {
        return 5
    }
    return value
}

pub fn make_priority(value: i64) -> Priority {
    let safe = clamp_priority(value)
    if safe == 1 {
        return Priority(1)
    }
    if safe == 2 {
        return Priority(2)
    }
    if safe == 3 {
        return Priority(3)
    }
    if safe == 4 {
        return Priority(4)
    }
    return Priority(5)
}

pub fn is_valid_port(value: u32) -> bool {
    return value >= 1 && value <= 65535
}
