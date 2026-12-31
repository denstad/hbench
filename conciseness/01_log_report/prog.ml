type acc = {
  mutable errors : int;
  mutable bytes : int;
  mutable lats : int list;
}

type row = {
  service : string;
  count : int;
  errors : int;
  bytes : int;
  min_ms : int;
  avg_ms : int;
  p95_ms : int;
  max_ms : int;
}

let parse_u64 s =
  let n = String.length s in
  if n = 0 then None
  else
    let rec loop i v =
      if i = n then Some v
      else
        let c = Char.code s.[i] in
        if c < 48 || c > 57 then None
        else loop (i + 1) (v * 10 + (c - 48))
    in
    loop 0 0

let escape_json s =
  let b = Buffer.create (String.length s + 2) in
  Buffer.add_char b '"';
  String.iter
    (fun c ->
      match c with
      | '"' -> Buffer.add_string b "\\\""
      | '\\' -> Buffer.add_string b "\\\\"
      | '\b' -> Buffer.add_string b "\\b"
      | '\x0c' -> Buffer.add_string b "\\f"
      | '\n' -> Buffer.add_string b "\\n"
      | '\r' -> Buffer.add_string b "\\r"
      | '\t' -> Buffer.add_string b "\\t"
      | x when Char.code x < 0x20 -> Buffer.add_string b (Printf.sprintf "\\u%04x" (Char.code x))
      | x -> Buffer.add_char b x)
    s;
  Buffer.add_char b '"';
  Buffer.contents b

let () =
  let header_seen = ref false in
  let matched = ref 0 in
  let filtered = ref 0 in
  let malformed = ref 0 in
  let groups : (string, acc) Hashtbl.t = Hashtbl.create 16 in
  (try
     while true do
       let line = String.trim (input_line stdin) in
       if line = "" || line.[0] = '#' then ()
       else if (not !header_seen) && line = "ts,env,service,path,status,latency_ms,bytes" then
         header_seen := true
       else
         match String.split_on_char ',' line with
         | [ ts_s; env; svc; path; st_s; lat_s; byt_s ] -> (
             match (parse_u64 ts_s, parse_u64 st_s, parse_u64 lat_s, parse_u64 byt_s) with
             | Some _, Some st, Some lat, Some byt
               when env <> "" && svc <> "" && path <> "" && st >= 100 && st <= 599 ->
                 if env <> "prod" || path = "/health" then incr filtered
                 else (
                   incr matched;
                   let g =
                     match Hashtbl.find_opt groups svc with
                     | Some x -> x
                     | None ->
                         let x = { errors = 0; bytes = 0; lats = [] } in
                         Hashtbl.add groups svc x;
                         x
                   in
                   if st >= 500 then g.errors <- g.errors + 1;
                   g.bytes <- g.bytes + byt;
                   g.lats <- lat :: g.lats)
             | _ -> incr malformed)
         | _ -> incr malformed
     done
   with End_of_file -> ());

  let rows =
    Hashtbl.fold
      (fun service g acc_rows ->
        let arr = Array.of_list g.lats in
        Array.sort Int.compare arr;
        let count = Array.length arr in
        let sum = Array.fold_left ( + ) 0 arr in
        let idx = max 0 (min (count - 1) (((95 * count + 99) / 100) - 1)) in
        {
          service;
          count;
          errors = g.errors;
          bytes = g.bytes;
          min_ms = arr.(0);
          avg_ms = sum / count;
          p95_ms = arr.(idx);
          max_ms = arr.(count - 1);
        }
        :: acc_rows)
      groups []
    |> List.sort (fun a b ->
           let c1 = Int.compare b.errors a.errors in
           if c1 <> 0 then c1
           else
             let c2 = Int.compare b.p95_ms a.p95_ms in
             if c2 <> 0 then c2 else String.compare a.service b.service)
  in

  Printf.printf "RESULT={\"matched\":%d,\"filtered\":%d,\"malformed\":%d,\"services\":["
    !matched !filtered !malformed;
  List.iteri
    (fun i r ->
      if i > 0 then print_char ',';
      Printf.printf
        "{\"service\":%s,\"count\":%d,\"errors\":%d,\"bytes\":%d,\"min_ms\":%d,\"avg_ms\":%d,\"p95_ms\":%d,\"max_ms\":%d}"
        (escape_json r.service) r.count r.errors r.bytes r.min_ms r.avg_ms r.p95_ms r.max_ms)
    rows;
  print_endline "]}"
