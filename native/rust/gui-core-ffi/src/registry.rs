use std::collections::HashMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex};

static NEXT_ID: AtomicU64 = AtomicU64::new(1);

pub fn next_id() -> u64 {
    loop {
        let id = NEXT_ID.fetch_add(1, Ordering::Relaxed);
        if id != 0 {
            return id;
        }
    }
}

struct Entry<T> {
    value: Arc<T>,
    refs: usize,
}

pub struct Table<T> {
    inner: Mutex<HashMap<u64, Entry<T>>>,
}

impl<T> Table<T> {
    pub fn new() -> Self {
        Self {
            inner: Mutex::new(HashMap::new()),
        }
    }

    pub fn insert(&self, value: Arc<T>) -> u64 {
        let mut guard = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        loop {
            let id = next_id();
            if !guard.contains_key(&id) {
                guard.insert(id, Entry { value, refs: 1 });
                return id;
            }
        }
    }

    pub fn get(&self, id: u64) -> Option<Arc<T>> {
        if id == 0 {
            return None;
        }
        let guard = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        guard.get(&id).map(|entry| Arc::clone(&entry.value))
    }

    pub fn retain(&self, id: u64) -> bool {
        if id == 0 {
            return false;
        }
        let mut guard = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        if let Some(entry) = guard.get_mut(&id) {
            entry.refs = entry.refs.saturating_add(1);
            true
        } else {
            false
        }
    }

    pub fn release(&self, id: u64) -> bool {
        if id == 0 {
            return false;
        }
        let removed = {
            let mut guard = self.inner.lock().unwrap_or_else(|e| e.into_inner());
            match guard.get_mut(&id) {
                None => return false,
                Some(entry) if entry.refs > 1 => {
                    entry.refs -= 1;
                    None
                }
                Some(_) => guard.remove(&id),
            }
        };
        drop(removed);
        true
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn retain_and_release_track_references_and_stale_ids() {
        let table = Table::new();
        let handle = table.insert(Arc::new(42usize));
        assert_eq!(*table.get(handle).unwrap(), 42);
        assert!(table.retain(handle));
        assert!(table.release(handle));
        assert!(table.get(handle).is_some());
        assert!(table.release(handle));
        assert!(table.get(handle).is_none());
        assert!(!table.release(handle));
        assert!(!table.retain(handle));
        assert!(!table.release(0));
    }
}
