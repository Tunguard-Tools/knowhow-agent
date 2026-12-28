import { readFileSync } from "node:fs"
import { stat } from "node:fs/promises"
import { homedir } from "node:os"
import { join, basename } from "node:path"
import { Plugin } from "@opencode/plugin"

/**
 * Tunguard RAG (VM 105) as OpenCode tools.
 *
 *   knowhow.collections — list dense collections the agent may search
 *   knowhow.search  — retrieval only, multi-query expansion, ~0.5 s
 *   knowhow.ask     — full RAG answer through vLLM (slow, optional)
 *   knowhow.status  — collection stats
 *
 * Collection selection: `knowhow.search`/`ask` accept an optional `collection`
 * argument. If omitted the server's default collection is used. The agent can
 * discover available collections first via `knowhow.collections`.
 *
 * The LAN API requires a bearer token. Resolution order:
 *   plugin options.apiKey -> KNOWHOW_KEY env -> ~/.config/opencode/knowhow.key
 *
 * Options (global opencode.jsonc):
 *   { "package": ".../knowhow-rag", "options": { "baseUrl": "http://192.168.11.108:8100" } }
 */

const DEFAULT_URL = "http://192.168.11.108:8100"
const SEARCH_TIMEOUT_MS = 20_000
const ASK_TIMEOUT_MS = 180_000
const MAX_OUTPUT_CHARS = 4_000

type Hit = {
  source: string
  section: string
  chunk_index: number
  score: number
  text: string
}

function readKeyFile(): string {
  try {
    return readFileSync(join(homedir(), ".config", "opencode", "knowhow.key"), "utf8").trim()
  } catch {
    return ""
  }
}

function abortAfter(ms: number, outer?: AbortSignal): AbortSignal {
  const timeout = AbortSignal.timeout(ms)
  const anyOf = (AbortSignal as unknown as { any?: (s: AbortSignal[]) => AbortSignal }).any
  if (anyOf && outer) return anyOf([timeout, outer])
  return timeout
}

function fmt(hits: Hit[], query: string): string {
  if (!hits.length) return `No results for "${query}".`
  const lines: string[] = [`Results for "${query}" (${hits.length}):`]
  let used = lines[0].length
  hits.forEach((h, i) => {
    const name = h.source.split(/[\\/]/).pop() ?? h.source
    const head = `\n[${i + 1}] ${name} :: ${h.section} :: chunk #${h.chunk_index} (score ${h.score.toFixed(3)})\n${h.source}`
    const body = h.text.replace(/\s+/g, " ").trim().slice(0, 700)
    const block = `${head}\n${body}`
    if (used + block.length > MAX_OUTPUT_CHARS) return
    lines.push(block)
    used += block.length
  })
  return lines.join("\n")
}

/** Fire/tunnel corpus: adding domain terms in EN/SK improves recall for the
 * small 0.6B embedding model, which is weak on Slovak-only queries. */
function variants(query: string): string[] {
  const q = query.trim()
  const out = [q]
  if (!/tunnel|tunel|požiar|poziar|fire|brand/i.test(q)) {
    out.push(`${q} fire safety tunnel`)
  }
  return out
}

export default Plugin.define({
  id: "knowhow-rag",
  async setup(ctx) {
    const base = ((ctx.options.baseUrl as string) ?? process.env.KNOWHOW_URL ?? DEFAULT_URL).replace(/\/+$/, "")
    const key = (ctx.options.apiKey as string) ?? process.env.KNOWHOW_KEY ?? readKeyFile()

    const call = async (path: string, body: unknown, ms: number, signal?: AbortSignal) => {
      if (!key) throw new Error("knowhow: no API key (set KNOWHOW_KEY or ~/.config/opencode/knowhow.key)")
      const res = await fetch(`${base}${path}`, {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${key}` },
        body: JSON.stringify(body),
        signal: abortAfter(ms, signal),
      })
      if (res.status === 401) throw new Error("knowhow: API key rejected (401)")
      if (res.status === 429) throw new Error("knowhow: rate limit reached, try again shortly")
      if (!res.ok) throw new Error(`knowhow: HTTP ${res.status} ${(await res.text()).slice(0, 200)}`)
      return (await res.json()) as Record<string, unknown>
    }

    const getInfo = async (signal?: AbortSignal) => {
      if (!key) throw new Error("knowhow: no API key")
      const res = await fetch(`${base}/info`, {
        headers: { Authorization: `Bearer ${key}` },
        signal: abortAfter(SEARCH_TIMEOUT_MS, signal),
      })
      if (!res.ok) throw new Error(`knowhow: HTTP ${res.status}`)
      return (await res.json()) as Record<string, unknown>
    }

    const getCollections = async (signal?: AbortSignal) => {
      if (!key) throw new Error("knowhow: no API key")
      const res = await fetch(`${base}/collections`, {
        headers: { Authorization: `Bearer ${key}` },
        signal: abortAfter(SEARCH_TIMEOUT_MS, signal),
      })
      if (!res.ok) throw new Error(`knowhow: HTTP ${res.status}`)
      return (await res.json()) as Record<string, unknown>
    }

    const search = async (query: string, topK: number, section?: string, signal?: AbortSignal, collection?: string) => {
      const merged = new Map<string, Hit>()
      // Variants run in parallel: same recall, one variant's latency instead
      // of the sum (each variant is a separate request against the rate limit).
      const datas = await Promise.all(
        variants(query).map((v) =>
          call("/search", { query: v, top_k: Math.min(topK * 2, 20), section: section || undefined, collection: collection || undefined }, SEARCH_TIMEOUT_MS, signal),
        ),
      )
      for (const data of datas) {
        for (const hit of (data.results as Hit[]) ?? []) {
          const k = `${hit.source}#${hit.chunk_index}`
          const prev = merged.get(k)
          if (!prev || hit.score > prev.score) merged.set(k, hit)
        }
      }
      return [...merged.values()].sort((a, b) => b.score - a.score).slice(0, topK)
    }

    await ctx.tool.transform((editor) => {
      editor.namespace({
        name: "knowhow",
        description: "Internal engineering knowledge base: fire safety, road/rail tunnels, ventilation, standards (STN, ČSN, EN, NFPA, ASHRAE, SIA), incident reports. ~10k documents / 1.36M chunks from the NAS. Multiple dense collections may exist; list them with knowhow.collections.",
      })

      editor.add({
        name: "search",
        description:
          "Semantic search over the internal knowledge base (retrieval only, no LLM). Returns file paths, section, chunk index, score and text snippets. Use it for questions about fire safety, tunnels, ventilation, standards and past incidents, then cite the file and section.",
        input: {
          type: "object",
          properties: {
            query: { type: "string", description: "Question or keywords; Slovak, Czech, German or English" },
            top_k: { type: "integer", minimum: 1, maximum: 10, description: "Number of results (default 5)" },
            section: { type: "string", description: "Optional folder/section filter, e.g. NFPA or 09_PBS_SK" },
            collection: {
              type: "string",
              description: "Optional dense collection to search in. Omit to use the default (main) collection. Discover names via knowhow.collections.",
            },
          },
          required: ["query"],
          additionalProperties: false,
        },
        options: { namespace: "knowhow" },
        execute: async (input, context) => {
          const { query, top_k, section, collection } = input as { query: string; top_k?: number; section?: string; collection?: string }
          try {
            const hits = await search(query, top_k ?? 5, section, context.signal, collection)
            return { content: fmt(hits, query) }
          } catch (err) {
            return { content: `knowhow.search failed: ${(err as Error).message}` }
          }
        },
      })

      editor.add({
        name: "ask",
        description:
          "Ask the RAG pipeline for a written answer (in the same language as the question) grounded in the knowledge base (uses the shared vLLM; slow, 5-30 s). Prefer 'search' unless you need a synthesized answer.",
        input: {
          type: "object",
          properties: {
            question: { type: "string" },
            top_k: { type: "integer", minimum: 1, maximum: 10 },
            collection: {
              type: "string",
              description: "Optional dense collection to search in. Omit to use the default (main) collection. Discover names via knowhow.collections.",
            },
          },
          required: ["question"],
          additionalProperties: false,
        },
        options: { namespace: "knowhow" },
        execute: async (input, context) => {
          const { question, top_k, collection } = input as { question: string; top_k?: number; collection?: string }
          try {
            const data = await call("/query", { query: question, top_k: top_k ?? 5, generate: true, collection: collection || undefined }, ASK_TIMEOUT_MS, context.signal)
            const sources = (data.sources as Hit[]) ?? []
            const list = sources
              .map((s, i) => `[${i + 1}] ${s.source.split(/[\\/]/).pop()} :: ${s.section} :: #${s.chunk_index}`)
              .join("\n")
            return { content: `${String(data.answer ?? "")}\n\nSources:\n${list}`.slice(0, MAX_OUTPUT_CHARS) }
          } catch (err) {
            return { content: `knowhow.ask failed: ${(err as Error).message}` }
          }
        },
      })

      editor.add({
        name: "status",
        description: "Knowledge base stats: document/chunk count and index status.",
        input: { type: "object", properties: {}, additionalProperties: false },
        options: { namespace: "knowhow" },
        execute: async (_input, context) => {
          try {
            const info = await getInfo(context.signal)
            return { content: JSON.stringify(info) }
          } catch (err) {
            return { content: `knowhow.status failed: ${(err as Error).message}` }
          }
        },
      })

      editor.add({
        name: "collections",
        description:
          "List the dense collections available on the RAG server (name, point count, status) plus which one is the default. Call this before knowhow.search/ask when the user wants a specific collection or when unsure where a topic lives.",
        input: { type: "object", properties: {}, additionalProperties: false },
        options: { namespace: "knowhow" },
        execute: async (_input, context) => {
          try {
            const data = await getCollections(context.signal)
            const rows = (data.collections as Array<Record<string, unknown>>) ?? []
            const def = String(data.default ?? "")
            const lines = [`Default collection: ${def || "?"}`]
            if (!rows.length) lines.push("(no collections reported)")
            for (const c of rows) {
              const name = String(c.collection ?? "?")
              const mark = name === def ? " (default)" : ""
              if (c.error) {
                lines.push(`- ${name}: error — ${c.error}`)
              } else {
                lines.push(`- ${name}${mark}: ${c.points_count ?? "?"} points, status ${c.status ?? "?"}`)
              }
            }
            return { content: lines.join("\n") }
          } catch (err) {
            return { content: `knowhow.collections failed: ${(err as Error).message}` }
          }
        },
      })

      editor.add({
        name: "upload",
        description:
          "Upload a document to the RAG knowledge base. Reads a local file and ingests it into the 'technical' collection. Supports PDF, DOC, DOCX, PPT, PPTX, TXT, MD, RTF, HTML. Max 50 MB.",
        input: {
          type: "object",
          properties: {
            path: { type: "string", description: "Absolute or relative path to the file to upload" },
            section: { type: "string", description: "Optional section/project label for metadata" },
          },
          required: ["path"],
          additionalProperties: false,
        },
        options: { namespace: "knowhow" },
        execute: async (input, context) => {
          const { path: filePath, section } = input as { path: string; section?: string }
          try {
            // Read file
            const buffer = readFileSync(filePath)
            const sizeMB = buffer.length / (1024 * 1024)
            if (sizeMB > 50) {
              return { content: `knowhow.upload failed: file too large (${sizeMB.toFixed(1)} MB, max 50 MB)` }
            }

            // Build multipart form data
            const formData = new FormData()
            const fileName = basename(filePath)
            const blob = new Blob([buffer])
            formData.append("file", blob, fileName)
            if (section) {
              formData.append("section", section)
            }

            // Upload
            const headers: Record<string, string> = {}
            if (key) {
              headers["Authorization"] = `Bearer ${key}`
            }

            const res = await fetch(`${base}/ingest`, {
              method: "POST",
              headers,
              body: formData,
              signal: abortAfter(ASK_TIMEOUT_MS, context.signal),
            })

            if (!res.ok) {
              const text = await res.text()
              return { content: `knowhow.upload failed: HTTP ${res.status} ${text.slice(0, 200)}` }
            }

            const result = await res.json() as Record<string, unknown>
            const lines = [
              `✓ Uploaded: ${fileName}`,
              `  Collection: ${result.collection}`,
              `  Chunks: ${result.chunks}`,
              `  Characters: ${result.chars}`,
              `  Time: ${result.took_ms} ms`,
            ]
            if (result.status === "empty" || result.status === "no_chunks") {
              lines.push(`  Warning: ${result.detail || result.status}`)
            }
            return { content: lines.join("\n") }
          } catch (err) {
            return { content: `knowhow.upload failed: ${(err as Error).message}` }
          }
        },
      })
    })
  },
})
