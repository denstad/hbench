open System
open System.Collections.Generic
open System.Text.Encodings.Web
open System.Text.Json

type Acc =
    { mutable Errors: int64
      mutable Bytes: int64
      Lats: ResizeArray<int64> }

let parseU64 (s: string) =
    if s.Length > 0 && Seq.forall (fun c -> c >= '0' && c <= '9') s then
        Some(int64 s)
    else
        None

let mutable headerSeen = false
let mutable matched = 0L
let mutable filtered = 0L
let mutable malformed = 0L
let groups = Dictionary<string, Acc>(StringComparer.Ordinal)

let lines =
    Seq.initInfinite (fun _ -> Console.In.ReadLine())
    |> Seq.takeWhile (not << isNull)

for raw in lines do
    let line = raw.Trim()
    if line.Length > 0 && line.[0] <> '#' then
        if not headerSeen && line = "ts,env,service,path,status,latency_ms,bytes" then
            headerSeen <- true
        else
            match line.Split(',') with
            | [| tsS; env; svc; path; stS; latS; bytS |] when
                env.Length > 0 && svc.Length > 0 && path.Length > 0 ->
                match parseU64 tsS, parseU64 stS, parseU64 latS, parseU64 bytS with
                | Some _, Some status, Some lat, Some nbytes when status >= 100L && status <= 599L ->
                    if env <> "prod" || path = "/health" then
                        filtered <- filtered + 1L
                    else
                        matched <- matched + 1L
                        let g =
                            match groups.TryGetValue(svc) with
                            | true, acc -> acc
                            | false, _ ->
                                let acc = { Errors = 0L; Bytes = 0L; Lats = ResizeArray() }
                                groups.[svc] <- acc
                                acc
                        if status >= 500L then
                            g.Errors <- g.Errors + 1L
                        g.Bytes <- g.Bytes + nbytes
                        g.Lats.Add(lat)
                | _ -> malformed <- malformed + 1L
            | _ -> malformed <- malformed + 1L

let jsonOpts = JsonSerializerOptions(Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping)

let services =
    groups
    |> Seq.map (fun kv ->
        let lats = kv.Value.Lats
        lats.Sort()
        let count = int64 lats.Count
        let idx = int (Math.Clamp((95L * count + 99L) / 100L - 1L, 0L, count - 1L))
        (kv.Key, count, kv.Value.Errors, kv.Value.Bytes, lats.[0], Seq.sum lats / count, lats.[idx], lats.[lats.Count - 1]))
    |> Seq.sortBy (fun (svc, _, errs, _, _, _, p95, _) -> (-errs, -p95, svc))
    |> Seq.map (fun (svc, cnt, errs, bytes, minMs, avgMs, p95Ms, maxMs) ->
        sprintf
            "{\"service\":%s,\"count\":%d,\"errors\":%d,\"bytes\":%d,\"min_ms\":%d,\"avg_ms\":%d,\"p95_ms\":%d,\"max_ms\":%d}"
            (JsonSerializer.Serialize(svc, jsonOpts)) cnt errs bytes minMs avgMs p95Ms maxMs)
    |> String.concat ","

printfn
    "RESULT={\"matched\":%d,\"filtered\":%d,\"malformed\":%d,\"services\":[%s]}"
    matched filtered malformed services
