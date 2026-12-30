import { useEffect, useState } from "react";
import { createApiClient, parsePriority, type Todo } from "./api";
import { loadValidators, type ValidatorsWasmExports } from "./validators";

const api = createApiClient("http://localhost:3000");

export default function App() {
  const [tasks, setTasks] = useState<Todo[]>([]);
  const [title, setTitle] = useState("");
  const [priority, setPriority] = useState(3);
  const [error, setError] = useState<string | null>(null);
  const [wasm, setWasm] = useState<ValidatorsWasmExports | null>(null);

  useEffect(() => {
    loadValidators("./validators.wasm").then(setWasm).catch(() => {});
    api.list_tasks().then(setTasks).catch((e) => setError(String(e)));
  }, []);

  async function onAdd(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    if (wasm && !wasm.is_valid_priority(BigInt(priority))) {
      setError("Priority must be between 1 and 5 (checked by NC WASM)");
      return;
    }
    try {
      const validPriority = parsePriority(priority);
      const created = await api.create_task({
        title: title.trim() || "Untitled task",
        priority: validPriority,
      });
      setTasks((prev) => [created, ...prev]);
      setTitle("");
    } catch (err) {
      setError(err instanceof Error ? err.message : String(err));
    }
  }

  return (
    <main style={{ maxWidth: 640, margin: "2rem auto", fontFamily: "system-ui" }}>
      <h1>NC Tasks</h1>
      <p>
        Backend: <strong>Nomancry</strong> · Frontend: <strong>React + TypeScript</strong> ·
        WASM Validator: <strong>{wasm ? "loaded" : "loading..."}</strong>
      </p>

      <form onSubmit={onAdd} style={{ display: "flex", gap: 8, marginBottom: 16 }}>
        <input
          value={title}
          onChange={(e) => setTitle(e.target.value)}
          placeholder="New task title..."
          style={{ flex: 1, padding: 8 }}
        />
        <input
          type="number"
          min={1}
          max={5}
          value={priority}
          onChange={(e) => setPriority(Number(e.target.value))}
          style={{ width: 64, padding: 8 }}
        />
        <button type="submit">Add</button>
      </form>

      {error && <p style={{ color: "crimson" }}>{error}</p>}

      <ul>
        {tasks.map((t) => (
          <li key={String(t.id)}>
            [P{t.priority}] {t.done ? "✅" : "⬜"} {t.title}
          </li>
        ))}
      </ul>
    </main>
  );
}
